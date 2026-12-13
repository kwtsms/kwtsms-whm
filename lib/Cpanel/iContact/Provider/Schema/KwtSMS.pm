package Cpanel::iContact::Provider::Schema::KwtSMS;

# kwtSMS for WHM: settings schema for the "kwtSMS" contact type.
# WHM shows these fields in Basic Setup and stores them in
# /etc/wwwacct.conf (shadow 0) and /etc/wwwacct.conf.shadow (shadow 1).
#
# Field order: WHM lists the settings sorted by key name, so the digit in
# KWTSMS1... to KWTSMS6... fixes the order on screen. Each setting carries
# "label" (shown in WHM's save message), "name" (the row title) and "help"
# (the description); all three start with "kwtSMS".

use strict;
use warnings;

our $VERSION = '1.1.0';

# kwtSMS logo, 32x32 PNG (WHM shows it at 16x16; 32 stays sharp on high-density screens).
my $ICON = 'data:image/png;base64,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';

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
        else                   { $n =~ s/^0+// }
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
            help    => 'kwtSMS recipient phone numbers: comma-separated mobile numbers that receive the alerts, with country code, for example 965XXXXXXXX. An 8-digit Kuwait number gets 965 added. Up to 200 numbers.',
            checkval => sub { return normalize_numbers( $_[0] ) },
        },
        KWTSMS1USERNAME => {
            shadow   => 1,
            type     => 'text',
            name     => 'kwtSMS: API username',
            label    => 'kwtSMS: API username',
            help     => 'kwtSMS API username: the API username from the API page of your kwtSMS account (not your login name or mobile number).',
            checkval => sub {
                my $v = _trim( _chars( $_[0] ) );
                return $v =~ /^[A-Za-z0-9_.\-]{1,15}$/ ? $v : '';
            },
        },
        KWTSMS2PASSWORD => {
            shadow   => 1,
            type     => 'password',
            name     => 'kwtSMS: API password',
            label    => 'kwtSMS: API password',
            help     => 'kwtSMS API password: the API password from the API page of your kwtSMS account (not your login password).',
            checkval => sub {
                my $v = _trim( _chars( $_[0] ) );
                return ( length($v) >= 1 && length($v) <= 30 ) ? $v : '';
            },
        },
        KWTSMS3SENDER => {
            shadow   => 0,
            type     => 'text',
            name     => 'kwtSMS: Sender ID',
            label    => 'kwtSMS: Sender ID',
            default  => 'KWT-SMS',
            help     => 'kwtSMS Sender ID, default KWT-SMS. KWT-SMS is a shared test sender: delivery is throttled and it is not for production. Register a private Sender ID in your kwtSMS account and enter it here.',
            checkval => sub {
                my $v = _trim( _chars( $_[0] ) );
                return $v =~ /^[A-Za-z0-9 _.\-]{1,11}$/ ? $v : '';
            },
        },
        KWTSMS4LIVE => {
            shadow  => 0,
            type    => 'binary',
            name    => 'kwtSMS: send real SMS',
            label   => 'kwtSMS: send real SMS',
            default => 0,
            help    => 'kwtSMS send real SMS. Off (default) = test mode: requests are sent with test=1 and nothing is delivered. On = real SMS: alerts are delivered and use credits.',
        },
        KWTSMS5MAXPAGES => {
            shadow   => 0,
            type     => 'text',
            name     => 'kwtSMS: max SMS pages per alert',
            label    => 'kwtSMS: max SMS pages per alert',
            default  => 1,
            help     => 'kwtSMS max SMS pages per alert: 1 to 7, default 1. One page is 160 characters, longer alerts use 153 characters per page. Longer text is cut.',
            checkval => sub {
                my $v = _trim( _chars( $_[0] ) );
                return ( $v =~ /^[1-7]$/ ) ? $v : '';
            },
        },
        KWTSMS6HOURLYCAP => {
            shadow   => 0,
            type     => 'text',
            name     => 'kwtSMS: max alerts per hour',
            label    => 'kwtSMS: max alerts per hour',
            default  => 10,
            help     => 'kwtSMS max alerts per hour, default 10. After this many alerts in one hour, further alerts are skipped and one short notice SMS is sent.',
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
