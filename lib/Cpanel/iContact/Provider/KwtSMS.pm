package Cpanel::iContact::Provider::KwtSMS;

# kwtSMS for WHM: sends WHM server alerts as SMS through the kwtSMS API.
# Contact Manager calls send() with the alert in $self->{args} and the
# saved Basic Setup values in $self->{contact}. send() dies on failure and
# returns 1 on success.

use strict;
use warnings;

use parent 'Cpanel::iContact::Provider';

our $VERSION = '1.1.1';

my $API_URL     = 'https://www.kwtsms.com/API/send/';
my $USER_AGENT  = "kwtsms-whm/$VERSION (cPanel; perl)";
my $CAP_MESSAGE = 'kwtSMS alerts: hourly cap reached, further alerts this hour are suppressed';

my $DEFAULT_LOG   = '/var/log/kwtsms-whm.log';
my $DEFAULT_STATE = '/var/cpanel/kwtsms-whm/state.json';

# Characters outside printable ASCII that have a clean ASCII form.
my %ASCII_MAP = (
    "\x{2018}" => "'",   "\x{2019}" => "'",   "\x{201A}" => "'",   "\x{201B}" => "'",
    "\x{201C}" => '"',   "\x{201D}" => '"',   "\x{201E}" => '"',   "\x{201F}" => '"',
    "\x{2010}" => '-',   "\x{2011}" => '-',   "\x{2012}" => '-',   "\x{2013}" => '-',
    "\x{2014}" => '-',   "\x{2015}" => '-',   "\x{2212}" => '-',
    "\x{2026}" => '...',
    "\x{00A0}" => ' ',   "\x{2002}" => ' ',   "\x{2003}" => ' ',   "\x{2009}" => ' ',
    "\x{202F}" => ' ',   "\x{3000}" => ' ',
    '[' => '(',  ']' => ')',  '{' => '(',  '}' => ')',
    '|' => '/',  "\\" => '/',
    '^' => '',   '~' => '',
);
my $ASCII_MAP_RE = '[' . join( '', map { sprintf( '\\x{%04X}', ord $_ ) } keys %ASCII_MAP ) . ']';

sub _now { return time }
sub _sleep { return sleep $_[0] }

sub _log_path   { return $ENV{KWTSMS_WHM_LOG}   || $DEFAULT_LOG }
sub _state_path { return $ENV{KWTSMS_WHM_STATE} || $DEFAULT_STATE }

# ---------------------------------------------------------------- message

# Reduce text to printable ASCII so it stays in one GSM-7 page budget.
sub _normalise {
    my ($text) = @_;
    $text = '' unless defined $text;
    if ( !utf8::is_utf8($text) ) {
        require Encode;
        my $dec = eval { Encode::decode( 'UTF-8', my $copy = $text, Encode::FB_CROAK() ) };
        $text = $dec if defined $dec;
    }
    $text =~ s/<[^>]*>//g;
    $text =~ s/($ASCII_MAP_RE)/$ASCII_MAP{$1}/ge;
    $text =~ s/\s+/ /g;
    $text =~ s/[^\x20-\x7E]//g;
    $text =~ s/ {2,}/ /g;
    $text =~ s/^ //;
    $text =~ s/ $//;
    return $text;
}

sub _budget {
    my ($pages) = @_;
    return $pages == 1 ? 160 : $pages * 153;
}

# SMS pages used by pure-ASCII text of this length.
sub _pages {
    my ($len) = @_;
    return 1 if $len <= 160;
    return int( ( $len + 152 ) / 153 );
}

# Cut to the page budget, at a word boundary when one is close, ending in "...".
sub _fit {
    my ( $text, $pages ) = @_;
    my $budget = _budget($pages);
    return $text if length($text) <= $budget;
    my $keep = $budget - 3;
    my $cut  = substr( $text, 0, $keep );
    if ( substr( $text, $keep, 1 ) ne ' ' ) {
        my $pos = rindex( $cut, ' ' );
        $cut = substr( $cut, 0, $pos ) if $pos >= 0 && $pos >= $keep - 20;
    }
    $cut =~ s/\s+$//;
    return $cut . '...';
}

sub _compose {
    my ( $subject, $body, $pages ) = @_;
    my $s = _normalise($subject);
    my $b = _normalise($body);
    my $text = ( length $s && length $b ) ? "$s: $b" : ( length $s ? $s : $b );
    return _fit( $text, $pages );
}

# ---------------------------------------------------------------- log and state

sub _mask {
    my ($n) = @_;
    return length($n) >= 8 ? substr( $n, 0, 3 ) . '****' . substr( $n, -4 ) : '****';
}

sub _log {
    my ( $live, $numbers, $pages, $result, $extra ) = @_;
    my @t = localtime( _now() );
    my $line = sprintf(
        "%04d-%02d-%02d %02d:%02d:%02d %s to=%s pages=%s result=%s%s\n",
        $t[5] + 1900, $t[4] + 1, $t[3], $t[2], $t[1], $t[0],
        $live ? 'LIVE' : 'TEST',
        join( ',', map { _mask($_) } @{ $numbers || [] } ),
        defined $pages ? $pages : 0,
        $result,
        ( defined $extra && length $extra ) ? " $extra" : '',
    );
    eval {    # logging must never break an alert
        my $old = umask 0077;
        my $ok  = open( my $fh, '>>', _log_path() );
        umask $old;
        if ($ok) {
            print {$fh} $line;
            close $fh;
            chmod 0600, _log_path();
        }
    };
    return;
}

# Count this send in the current hour under a lock. Returns (allowed, notify).
sub _cap_check {
    my ($cap) = @_;
    require JSON::PP;
    require Fcntl;
    my $path = _state_path();
    my ($dir) = $path =~ m{^(.*)/[^/]+$};
    if ( defined $dir && !-d $dir ) {
        mkdir $dir, 0700 or die "kwtSMS: cannot create $dir: $!\n";
    }
    my $old = umask 0077;
    my $ok  = open( my $lock, '>>', "$path.lock" );
    umask $old;
    die "kwtSMS: cannot open state lock: $!\n" unless $ok;
    flock( $lock, Fcntl::LOCK_EX() );

    my @t    = localtime( _now() );
    my $hour = sprintf( '%04d%02d%02d%02d', $t[5] + 1900, $t[4] + 1, $t[3], $t[2] );
    my $st   = { hour => $hour, count => 0, notified => 0 };
    if ( open( my $in, '<', $path ) ) {
        local $/;
        my $raw  = <$in>;
        close $in;
        my $data = eval { JSON::PP::decode_json($raw) };
        $st = $data if ref $data eq 'HASH' && ( $data->{hour} || '' ) eq $hour;
    }
    $st->{count}    ||= 0;
    $st->{notified} ||= 0;

    my @res;
    if ( $st->{count} < $cap ) {
        $st->{count}++;
        @res = ( 1, 0 );
    }
    elsif ( !$st->{notified} ) {
        $st->{notified} = 1;
        @res = ( 0, 1 );
    }
    else {
        @res = ( 0, 0 );
    }

    my $tmp = "$path.tmp$$";
    $old = umask 0077;
    $ok  = open( my $out, '>', $tmp );
    umask $old;
    if ($ok) {
        print {$out} JSON::PP->new->canonical->encode($st);
        close $out;
        chmod 0600, $tmp;
        rename $tmp, $path;
    }
    close $lock;
    return @res;
}

# ---------------------------------------------------------------- HTTP

# The only network call. Returns the HTTP::Tiny response hashref.
sub _post {
    my ( $url, $json ) = @_;
    require HTTP::Tiny;
    my $http = HTTP::Tiny->new(
        agent      => $USER_AGENT,
        timeout    => 10,
        verify_SSL => 1,
    );
    return $http->request(
        'POST', $url,
        {
            headers => {
                'Content-Type' => 'application/json',
                'Accept'       => 'application/json',
                'User-Agent'   => $USER_AGENT,
            },
            content => $json,
        }
    );
}

# Send one message. Logs the outcome, dies on failure, returns 1 on success.
sub _deliver {
    my ( $cfg, $message, $numbers ) = @_;
    require JSON::PP;
    my $pages = _pages( length $message );
    my $live  = $cfg->{live};

    my $json = JSON::PP->new->canonical->utf8->encode(
        {
            username => $cfg->{username},
            password => $cfg->{password},
            sender   => $cfg->{sender},
            mobile   => join( ',', @$numbers ),
            message  => $message,
            test     => $live ? '0' : '1',
        }
    );

    my ( $res, $data );
    for my $try ( 1 .. 2 ) {
        $res  = _post( $API_URL, $json );
        $data = ( ref $res eq 'HASH' && defined $res->{content} && length $res->{content} )
          ? eval { JSON::PP::decode_json( $res->{content} ) }
          : undef;

        # ERR028 (same number too soon) rejects the whole request and sends nothing:
        # wait out the account window (default 10 s) once, then send again.
        last unless $try == 1 && ref $data eq 'HASH' && ( $data->{code} || '' ) eq 'ERR028';
        _log( $live, $numbers, $pages, 'RETRY', 'code=ERR028' );
        _sleep(11);
    }

    if ( ref $data ne 'HASH' || !defined $data->{result} ) {
        my $status = ( ref $res eq 'HASH' && $res->{status} ) ? $res->{status} : 0;
        my $reason = ( ref $res eq 'HASH' && defined $res->{reason} ) ? $res->{reason} : 'no response';
        _log( $live, $numbers, $pages, 'ERROR', "code=HTTP$status" );
        die "kwtSMS: request failed (HTTP $status $reason)\n";
    }

    if ( $data->{result} eq 'OK' ) {
        _log(
            $live, $numbers, $pages, 'OK',
            join( ' ',
                'msg-id=' . ( defined $data->{'msg-id'} ? $data->{'msg-id'} : '' ),
                'charged=' . ( defined $data->{'points-charged'} ? $data->{'points-charged'} : '' ),
                'balance=' . ( defined $data->{'balance-after'}  ? $data->{'balance-after'}  : '' ) )
        );
        return 1;
    }

    my $code = defined $data->{code}        ? $data->{code}        : 'ERR';
    my $desc = defined $data->{description} ? $data->{description} : 'unknown error';
    _log( $live, $numbers, $pages, 'ERROR', "code=$code" );
    die "kwtSMS $code: $desc\n";
}

# ---------------------------------------------------------------- send

# Saved settings use the numbered keys (KWTSMS1USERNAME ...). Fall back to the
# 1.0.0 key names so a server that saved settings with 1.0.0 keeps working.
my %LEGACY_KEY = (
    KWTSMS1USERNAME  => 'KWTSMSUSERNAME',
    KWTSMS2PASSWORD  => 'KWTSMSPASSWORD',
    KWTSMS3SENDER    => 'KWTSMSSENDER',
    KWTSMS4LIVE      => 'KWTSMSLIVE',
    KWTSMS5MAXPAGES  => 'KWTSMSMAXPAGES',
    KWTSMS6HOURLYCAP => 'KWTSMSHOURLYCAP',
);

# Returns the settings under the old short names; an empty new value falls back to the old key.
sub effective_settings {
    my ($raw) = @_;
    my %c = %{ $raw || {} };
    for my $new ( keys %LEGACY_KEY ) {
        my $old = $LEGACY_KEY{$new};
        $c{$old} = $c{$new} if defined $c{$new} && length $c{$new};
    }
    return \%c;
}

# Sends one fixed test alert to the saved recipients (CONTACTKWTSMS in the
# contact settings). Used by bin/kwtsms-whm-test; dies on failure like send().
sub test_send {
    my ($self) = @_;
    require Sys::Hostname;
    my $c    = $self->{contact} || {};
    my $text = 'kwtSMS for WHM test from ' . Sys::Hostname::hostname();
    my @to   = grep { length } split /[,;\s]+/, defined $c->{CONTACTKWTSMS} ? $c->{CONTACTKWTSMS} : '';
    $self->{args} = { subject => 'Test', text_body => \$text, to => \@to };
    return $self->send;
}

sub send {
    my ($self) = @_;

    require Cpanel::iContact::Provider::Schema::KwtSMS;

    my $c    = effective_settings( $self->{contact} );
    my $args = $self->{args}    || {};

    my $username = defined $c->{KWTSMSUSERNAME} ? $c->{KWTSMSUSERNAME} : '';
    my $password = defined $c->{KWTSMSPASSWORD} ? $c->{KWTSMSPASSWORD} : '';
    die "kwtSMS: API username or password is not set (WHM > Basic Setup)\n"
      unless length $username && length $password;

    my $sender = ( defined $c->{KWTSMSSENDER} && length $c->{KWTSMSSENDER} ) ? $c->{KWTSMSSENDER} : 'KWT-SMS';
    my $pages  = ( defined $c->{KWTSMSMAXPAGES} && $c->{KWTSMSMAXPAGES} =~ /^[1-7]$/ ) ? $c->{KWTSMSMAXPAGES} + 0 : 1;
    my $cap    = ( defined $c->{KWTSMSHOURLYCAP} && $c->{KWTSMSHOURLYCAP} =~ /^\d{1,4}$/ && $c->{KWTSMSHOURLYCAP} >= 1 )
      ? $c->{KWTSMSHOURLYCAP} + 0
      : 10;
    my $live = ( $c->{KWTSMSLIVE} && $c->{KWTSMSLIVE} ne '0' ) ? 1 : 0;

    my $to = $args->{to};
    $to = [$to] if defined $to && ref $to ne 'ARRAY';
    my $list = Cpanel::iContact::Provider::Schema::KwtSMS::normalize_numbers( join( ',', grep { defined } @{ $to || [] } ) );
    my @numbers = split /,/, $list;
    die "kwtSMS: no valid recipient phone number (WHM > Basic Setup)\n" unless @numbers;

    my $body = $args->{text_body};
    $body = $$body if ref $body eq 'SCALAR';
    my $message = _compose( $args->{subject}, $body, $pages );
    die "kwtSMS: alert text is empty\n" unless length $message;

    my $cfg = { username => $username, password => $password, sender => $sender, live => $live };

    my ( $allowed, $notify ) = _cap_check($cap);
    if ( !$allowed ) {
        if ($notify) {
            _deliver( $cfg, $CAP_MESSAGE, \@numbers );
        }
        else {
            _log( $live, \@numbers, 0, 'SKIPPED', 'reason=hourly-cap' );
        }
        return 1;
    }

    return _deliver( $cfg, $message, \@numbers );
}

1;
