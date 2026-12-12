package Cpanel::iContact::Provider::Schema::KwtSMS;

# kwtSMS for WHM: settings schema for the "kwtSMS" contact type.
# WHM shows these fields in Basic Setup and stores them in
# /etc/wwwacct.conf (shadow 0) and /etc/wwwacct.conf.shadow (shadow 1).

use strict;
use warnings;

our $VERSION = '1.0.0';

my $ICON = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAIAAACQkWg2AAAAHklEQVR4nGPgts0mCTEAsVTxCyLRqIZRDQOtgSQEAPRkR5gtiDuhAAAAAElFTkSuQmCC';

sub _trim {
    my ($v) = @_;
    $v = '' unless defined $v;
    $v =~ s/^\s+//;
    $v =~ s/\s+$//;
    return $v;
}

# Settings arrive as UTF-8 bytes from the web form; work on characters.
sub _chars {
    my ($v) = @_;
    $v = '' unless defined $v;
    if ( !utf8::is_utf8($v) ) {
        require Encode;
        my $dec = eval { Encode::decode( 'UTF-8', my $copy = $v, Encode::FB_CROAK() ) };
        $v = $dec if defined $dec;
    }
    return $v;
}

# Turn a free-form list of phone numbers into "965XXXXXXXX,965XXXXXXXX" (or '').
sub normalize_numbers {
    my ($raw) = @_;
    my $text = _chars($raw);
    my ( %seen, @out );
    for my $part ( split /[,;\r\n]+/, $text ) {
        my $n = $part;

        # Arabic-Indic and Persian digits to Latin
        $n =~ tr/\x{0660}-\x{0669}/0-9/;
        $n =~ tr/\x{06F0}-\x{06F9}/0-9/;

        # strip separators: + space dash dot brackets
        $n =~ s/[+\s\-.()\[\]]//g;
        next unless $n =~ /^\d+$/;
        if ( length($n) == 8 ) { $n = '965' . $n }
        else                   { $n =~ s/^00// }
        next unless $n =~ /^\d{8,15}$/;
        next if $seen{$n}++;
        push @out, $n;
        last if @out >= 200;
    }
    return join( ',', @out );
}

sub get_settings {
    return {
        CONTACTKWTSMS => {
            name    => 'KwtSMS',
            shadow  => 0,
            type    => 'text',
            label   => 'kwtSMS: recipient phone numbers',
            help    => 'Comma-separated mobile numbers that receive the alerts, with country code, for example 965XXXXXXXX. An 8-digit Kuwait number gets 965 added. Up to 200 numbers.',
            checkval => sub { return normalize_numbers( $_[0] ) },
        },
        KWTSMSUSERNAME => {
            shadow   => 1,
            type     => 'text',
            label    => 'kwtSMS: API username',
            help     => 'The API username from the API page of your kwtSMS account (not your login name or mobile number).',
            checkval => sub {
                my $v = _trim( _chars( $_[0] ) );
                return $v =~ /^[A-Za-z0-9_.\-]{1,15}$/ ? $v : '';
            },
        },
        KWTSMSPASSWORD => {
            shadow   => 1,
            type     => 'password',
            label    => 'kwtSMS: API password',
            help     => 'The API password from the API page of your kwtSMS account (not your login password).',
            checkval => sub {
                my $v = _trim( _chars( $_[0] ) );
                return ( length($v) >= 1 && length($v) <= 30 ) ? $v : '';
            },
        },
        KWTSMSSENDER => {
            shadow   => 0,
            type     => 'text',
            label    => 'kwtSMS: Sender ID',
            help     => 'Default KWT-SMS. KWT-SMS is a shared test sender: delivery is throttled and it is not for production. Register a private Sender ID in your kwtSMS account and enter it here.',
            checkval => sub {
                my $v = _trim( _chars( $_[0] ) );
                return $v =~ /^[A-Za-z0-9 _.\-]{1,11}$/ ? $v : '';
            },
        },
        KWTSMSLIVE => {
            shadow => 0,
            type   => 'binary',
            label  => 'kwtSMS: send real SMS',
            help   => 'Unchecked = test mode: requests are sent with test=1 and nothing is delivered. Check this box to deliver SMS and use credits.',
        },
        KWTSMSMAXPAGES => {
            shadow   => 0,
            type     => 'text',
            label    => 'kwtSMS: max SMS pages per alert',
            help     => '1 to 7, default 1. One page is 160 characters, longer alerts use 153 characters per page. Longer text is cut.',
            checkval => sub {
                my $v = _trim( _chars( $_[0] ) );
                return ( $v =~ /^[1-7]$/ ) ? $v : '';
            },
        },
        KWTSMSHOURLYCAP => {
            shadow   => 0,
            type     => 'text',
            label    => 'kwtSMS: max alerts per hour',
            help     => 'Default 10. After this many alerts in one hour, further alerts are skipped and one short notice SMS is sent.',
            checkval => sub {
                my $v = _trim( _chars( $_[0] ) );
                return ( $v =~ /^\d{1,4}$/ && $v >= 1 ) ? ( $v + 0 ) : '';
            },
        },
    };
}

sub get_config {
    return {
        default_level => 'All',
        display_name  => 'kwtSMS',
        icon_name     => 'kwtSMS',
        icon          => $ICON,
    };
}

1;
