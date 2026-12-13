use strict;
use warnings;
use FindBin;
use lib "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use File::Temp qw(tempdir);
use JSON::PP ();
use Test::More;

require Cpanel::iContact::Provider::KwtSMS;
my $P = 'Cpanel::iContact::Provider::KwtSMS';

my $dir = tempdir( CLEANUP => 1 );
local $ENV{KWTSMS_WHM_LOG}   = "$dir/test.log";
local $ENV{KWTSMS_WHM_STATE} = "$dir/state/state.json";

my $PASS = 'S3cretPw!';
my @calls;
my $reply;
{
    no warnings 'redefine';
    *Cpanel::iContact::Provider::KwtSMS::_post = sub {
        my ( $url, $json ) = @_;
        push @calls, { url => $url, json => $json, body => JSON::PP::decode_json($json) };
        return ref $reply eq 'CODE' ? $reply->() : $reply;
    };
}
my $now = 1_800_000_000;
{
    no warnings 'redefine';
    *Cpanel::iContact::Provider::KwtSMS::_now = sub { $now };
}

sub ok_reply {
    return { success => 1, status => 200, reason => 'OK',
        content => '{"result":"OK","msg-id":"MSG123","numbers":1,"points-charged":1,"balance-after":99,"unix-timestamp":1}' };
}
sub err_reply {
    my ( $code, $desc ) = @_;
    return { success => 1, status => 200, reason => 'OK',
        content => qq({"result":"ERROR","code":"$code","description":"$desc"}) };
}
sub reset_state {
    unlink glob("$dir/state/*"), $ENV{KWTSMS_WHM_LOG};
    @calls = ();
    $reply = \&ok_reply;
}
sub mk {
    my (%o) = @_;
    return $P->new(
        contact => { KWTSMSUSERNAME => 'apiuser', KWTSMSPASSWORD => $PASS, KWTSMSSENDER => 'MyShop', %{ $o{contact} || {} } },
        args    => $o{args} || {},
    );
}
sub logtext {
    open my $fh, '<', $ENV{KWTSMS_WHM_LOG} or return '';
    local $/;
    return <$fh>;
}

# request shape and test flag
reset_state();
ok( mk()->send, 'send returns true' );
is( scalar @calls, 1, 'one POST' );
is( $calls[0]{url}, 'https://www.kwtsms.com/API/send/', 'endpoint' );
my $b = $calls[0]{body};
is( $b->{username}, 'apiuser', 'username' );
is( $b->{password}, $PASS, 'password' );
is( $b->{sender}, 'MyShop', 'sender' );
is( $b->{mobile}, '96500000001', 'mobile' );
is( $b->{test}, '1', 'test is "1" by default' );
is( $b->{message}, '(host.example.com) Disk warning: Disk usage is high on /home Used: 91%', 'message is SUBJECT: BODY, normalised' );

reset_state();
mk( contact => { KWTSMSLIVE => '1' } )->send;
is( $calls[0]{body}{test}, '0', 'test is "0" when live' );
reset_state();
mk( contact => { KWTSMSLIVE => '0' } )->send;
is( $calls[0]{body}{test}, '1', 'live "0" stays test' );

reset_state();
mk( contact => { KWTSMSSENDER => '' } )->send;
is( $calls[0]{body}{sender}, 'KWT-SMS', 'sender defaults to KWT-SMS' );

reset_state();
mk( args => { to => [ '96500000001', '96500000002,96500000001', '50000003' ] } )->send;
is( $calls[0]{body}{mobile}, '96500000001,96500000002,96550000003', 'recipients merged, deduped, normalised' );

# page budget through send
reset_state();
mk( args => { text_body => \( 'word ' x 100 ) } )->send;
ok( length( $calls[0]{body}{message} ) <= 160, 'default budget 160' );
reset_state();
mk( contact => { KWTSMSMAXPAGES => 2 }, args => { text_body => \( 'word ' x 100 ) } )->send;
ok( length( $calls[0]{body}{message} ) <= 306 && length( $calls[0]{body}{message} ) > 160, '2 pages budget 306' );
like( $calls[0]{body}{message}, qr/^[\x20-\x7E]*$/, 'message is ASCII' );

# plain scalar body accepted
reset_state();
mk( args => { text_body => 'plain body' } )->send;
like( $calls[0]{body}{message}, qr/: plain body$/, 'scalar text_body' );

# config and recipient errors
reset_state();
eval { mk( contact => { KWTSMSPASSWORD => '' } )->send };
like( $@, qr/username or password is not set/, 'missing password dies' );
eval { mk( args => { to => ['garbage'] } )->send };
like( $@, qr/no valid recipient/, 'no recipient dies' );
is( scalar @calls, 0, 'no request on config errors' );

# API errors
reset_state();
$reply = err_reply( 'ERR003', 'Authentication error' );
eval { mk()->send };
like( $@, qr/^kwtSMS ERR003: Authentication error/, 'ERR reply dies with code and description' );
like( logtext(), qr/result=ERROR code=ERR003/, 'error logged' );

my @slept;
{
    no warnings 'redefine';
    *Cpanel::iContact::Provider::KwtSMS::_sleep = sub { push @slept, $_[0]; return $_[0] };
}
reset_state();
my @seq = ( err_reply( 'ERR028', 'Too soon' ), ok_reply() );
$reply = sub { shift @seq };
my $r = eval { mk()->send };
is( $@, '', 'ERR028 then OK does not die' );
ok( $r, 'ERR028 then OK returns true' );
is( scalar @calls, 2, 'ERR028 retried once' );
is_deeply( \@slept, [11], 'waited 11 s before the retry' );
like( logtext(), qr/result=RETRY code=ERR028.*\n.*result=OK/, 'retry and OK logged' );

reset_state();
@slept = ();
$reply = err_reply( 'ERR028', 'Too soon' );
eval { mk()->send };
like( $@, qr/^kwtSMS ERR028: Too soon/, 'ERR028 twice dies' );
is( scalar @calls, 2, 'only one retry' );
like( logtext(), qr/result=ERROR code=ERR028/, 'second ERR028 logged as error' );

reset_state();
$reply = { success => '', status => 599, reason => 'Internal Exception', content => 'Could not connect' };
eval { mk()->send };
like( $@, qr/request failed \(HTTP 599/, 'transport error dies' );
is( scalar @calls, 1, 'no retry' );
reset_state();
$reply = { success => '', status => 502, reason => 'Bad Gateway', content => '<html>x</html>' };
eval { mk()->send };
like( $@, qr/HTTP 502/, 'non-JSON HTTP error dies' );

# log content
reset_state();
mk( args => { subject => 'TOPSECRETSUBJECT', text_body => \'TOPSECRETBODY' } )->send;
my $log = logtext();
like( $log, qr/ TEST to=965\*\*\*\*0001 pages=1 result=OK msg-id=MSG123 charged=1 balance=99\n/, 'log line, TEST, masked number, ids' );
unlike( $log, qr/\Q$PASS\E/, 'log has no password' );
unlike( $log, qr/TOPSECRET/, 'log has no message body' );
unlike( $log, qr/96500000001/, 'log has no full number' );
is( sprintf( '%04o', ( stat $ENV{KWTSMS_WHM_LOG} )[2] & 07777 ), '0600', 'log mode 0600' );
is( sprintf( '%04o', ( stat "$dir/state/state.json" )[2] & 07777 ), '0600', 'state mode 0600' );
is( sprintf( '%04o', ( stat "$dir/state" )[2] & 07777 ), '0700', 'state dir mode 0700' );
reset_state();
mk( contact => { KWTSMSLIVE => 1 } )->send;
like( logtext(), qr/ LIVE to=/, 'LIVE shown when live' );

# password never in die text either
reset_state();
$reply = err_reply( 'ERR003', 'bad' );
eval { mk()->send };
unlike( $@, qr/\Q$PASS\E/, 'no password in die text' );

# hourly cap
reset_state();
$reply = \&ok_reply;
for ( 1 .. 3 ) { mk( contact => { KWTSMSHOURLYCAP => 3 } )->send }
is( scalar @calls, 3, 'three sends under cap 3' );
mk( contact => { KWTSMSHOURLYCAP => 3 } )->send;
is( scalar @calls, 4, 'first over-cap alert sends one notice' );
is( $calls[3]{body}{message}, 'kwtSMS alerts: hourly cap reached, further alerts this hour are suppressed', 'cap notice text' );
mk( contact => { KWTSMSHOURLYCAP => 3 } )->send for 1 .. 5;
is( scalar @calls, 4, 'further alerts skipped, no more notices' );
like( logtext(), qr/result=SKIPPED reason=hourly-cap/, 'skip logged' );
$now += 3600;
mk( contact => { KWTSMSHOURLYCAP => 3 } )->send;
is( scalar @calls, 5, 'next hour sends again' );
reset_state();
mk()->send for 1 .. 10;
is( scalar @calls, 10, 'default cap is 10' );
mk()->send;
is( scalar @calls, 11, 'alert 11 triggers the notice only' );
mk()->send;
is( scalar @calls, 11, 'alert 12 skipped' );

# numbered keys (1.1.0) are read, and win over 1.0.0 keys
reset_state();
$P->new(
    contact => { KWTSMS1USERNAME => 'newuser', KWTSMS2PASSWORD => 'newpw', KWTSMS3SENDER => 'NewSnd', KWTSMS4LIVE => '1' },
)->send;
is( $calls[0]{body}{username}, 'newuser', 'numbered username used' );
is( $calls[0]{body}{password}, 'newpw',   'numbered password used' );
is( $calls[0]{body}{sender},   'NewSnd',  'numbered sender used' );
is( $calls[0]{body}{test},     '0',       'numbered live On sends real' );
reset_state();
mk( contact => { KWTSMS1USERNAME => 'newuser', KWTSMS4LIVE => '0', KWTSMSLIVE => '1' } )->send;
is( $calls[0]{body}{username}, 'newuser', 'numbered key wins over 1.0.0 key' );
is( $calls[0]{body}{test},     '1',       'numbered live Off wins over 1.0.0 live On' );
reset_state();
mk( contact => { KWTSMS1USERNAME => '' } )->send;
is( $calls[0]{body}{username}, 'apiuser', 'empty numbered key falls back to 1.0.0 key' );

# empty or invalid pages and cap behave as the defaults 1 and 10
reset_state();
mk( contact => { KWTSMS5MAXPAGES => '', KWTSMS6HOURLYCAP => '' }, args => { text_body => \( 'word ' x 100 ) } )->send;
ok( length( $calls[0]{body}{message} ) <= 160, 'empty pages = 1 page' );
reset_state();
mk( contact => { KWTSMS6HOURLYCAP => '' } )->send for 1 .. 12;
is( scalar @calls, 11, 'empty cap = 10 alerts, then the notice' );

# test hook: sends the fixed test text to the saved recipients
reset_state();
my $th = $P->new(
    contact => { CONTACTKWTSMS => '96500000009, 96500000008', KWTSMS1USERNAME => 'apiuser', KWTSMS2PASSWORD => $PASS },
);
ok( $th->test_send, 'test_send returns true' );
is( $calls[0]{body}{mobile}, '96500000009,96500000008', 'test_send uses saved recipients' );
like( $calls[0]{body}{message}, qr/^Test: kwtSMS for WHM test from \S+$/, 'test_send text' );
is( $calls[0]{body}{test}, '1', 'test_send honours test mode' );

done_testing;
