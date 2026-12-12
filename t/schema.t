use strict;
use warnings;
use FindBin;
use lib "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use Test::More;

use_ok('Cpanel::iContact::Provider::Schema::KwtSMS');
my $S = Cpanel::iContact::Provider::Schema::KwtSMS::get_settings();

# structure
my @contact = grep { /^CONTACT/ } keys %$S;
is_deeply( \@contact, ['CONTACTKWTSMS'], 'exactly one CONTACT key' );
is( $S->{CONTACTKWTSMS}{name}, 'KwtSMS', 'name selects the provider' );
is( $S->{CONTACTKWTSMS}{shadow}, 0, 'recipients are not secret' );
is( $S->{KWTSMSUSERNAME}{shadow}, 1, 'username shadow' );
is( $S->{KWTSMSPASSWORD}{shadow}, 1, 'password shadow' );
is( $S->{KWTSMSPASSWORD}{type}, 'password', 'password type' );
is( $S->{KWTSMSLIVE}{type}, 'binary', 'live is a checkbox' );
like( $S->{KWTSMSSENDER}{help}, qr/shared test sender/, 'sender help warns about KWT-SMS' );
for my $k ( sort keys %$S ) {
    ok( length $S->{$k}{label} && length $S->{$k}{help}, "$k has label and help" );
}

my $cfg = Cpanel::iContact::Provider::Schema::KwtSMS::get_config();
is( $cfg->{default_level}, 'All', 'default level' );
is( $cfg->{display_name}, 'kwtSMS', 'display name' );
is( $cfg->{icon_name}, 'kwtSMS', 'icon name' );
like( $cfg->{icon}, qr{^data:image/png;base64,[A-Za-z0-9+/=]+$}, 'icon is a PNG data URI' );

# phone checkval
my $ph = $S->{CONTACTKWTSMS}{checkval};
sub arabic  { my $s = shift; $s =~ tr/0-9/\x{0660}-\x{0669}/; $s }
sub persian { my $s = shift; $s =~ tr/0-9/\x{06F0}-\x{06F9}/; $s }
is( $ph->('96500000001'), '96500000001', 'plain number' );
is( $ph->('+96500000001'), '96500000001', 'plus stripped' );
is( $ph->('0096500000001'), '96500000001', '00 stripped' );
is( $ph->('00096500000001'), '96500000001', 'all leading zeros stripped' );
is( $ph->('965 0000 0001'), '96500000001', 'spaces stripped' );
is( $ph->('+965-0000-0001'), '96500000001', 'dashes stripped' );
is( $ph->('(965) 00000001'), '96500000001', 'brackets stripped' );
is( $ph->( arabic('96500000001') ), '96500000001', 'Arabic-Indic digits' );
is( $ph->( persian('96500000001') ), '96500000001', 'Persian digits' );
is( $ph->('00000001'), '96500000001', '8-digit Kuwait number gets 965' );
is( $ph->( arabic('00000001') ), '96500000001', '8-digit Arabic digits' );
is( $ph->('96500000001, 96500000002'), '96500000001,96500000002', 'comma list' );
is( $ph->('96500000001,96500000001,00000001'), '96500000001', 'dedupe' );
is( $ph->('99912345678'), '99912345678', '11-digit foreign number kept' );
is( $ph->('abc'), '', 'garbage -> empty' );
is( $ph->('12345'), '', 'too short -> empty' );
is( $ph->('1234567890123456'), '', 'too long -> empty' );
is( $ph->('12ab34567890'), '', 'letters inside -> dropped' );
is( $ph->('abc, 96500000001'), '96500000001', 'bad entry dropped, good kept' );
is( $ph->(''), '', 'empty' );
is( $ph->(undef), '', 'undef' );
my $many = join ',', map { sprintf '9990%07d', $_ } 1 .. 250;
my @kept = split /,/, $ph->($many);
is( scalar @kept, 200, 'max 200 numbers' );

# other checkvals
my $u = $S->{KWTSMSUSERNAME}{checkval};
is( $u->('  user_1  '), 'user_1', 'username trimmed' );
is( $u->('has space'), '', 'username with space rejected' );
is( $u->('x' x 16), '', 'username over 15 rejected' );
is( $u->('x' x 15), 'x' x 15, 'username 15 ok' );
my $p = $S->{KWTSMSPASSWORD}{checkval};
is( $p->(' pw d '), 'pw d', 'password trimmed' );
is( $p->('x' x 31), '', 'password over 30 rejected' );
is( $p->('x' x 30), 'x' x 30, 'password 30 ok' );
is( $p->(''), '', 'empty password' );
my $s = $S->{KWTSMSSENDER}{checkval};
is( $s->(' KWT-SMS '), 'KWT-SMS', 'sender trimmed' );
is( $s->('MyShop'), 'MyShop', 'sender ok' );
is( $s->('x' x 12), '', 'sender over 11 rejected' );
is( $s->('bad!'), '', 'sender punctuation rejected' );
my $m = $S->{KWTSMSMAXPAGES}{checkval};
is( $m->($_), $_, "pages $_ ok" ) for 1 .. 7;
is( $m->('0'), '', 'pages 0 rejected' );
is( $m->('8'), '', 'pages 8 rejected' );
is( $m->('x'), '', 'pages text rejected' );
my $h = $S->{KWTSMSHOURLYCAP}{checkval};
is( $h->('10'), 10, 'cap 10' );
is( $h->('0'), '', 'cap 0 rejected' );
is( $h->('-3'), '', 'cap negative rejected' );

done_testing;
