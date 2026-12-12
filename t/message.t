use strict;
use warnings;
use FindBin;
use lib "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use Test::More;

require Cpanel::iContact::Provider::KwtSMS;
my $P = 'Cpanel::iContact::Provider::KwtSMS';
sub norm { no strict 'refs'; return &{"${P}::_normalise"}(@_) }
sub fit  { no strict 'refs'; return &{"${P}::_fit"}(@_) }
sub comp { no strict 'refs'; return &{"${P}::_compose"}(@_) }

# normalisation (input written with escapes so the files stay ASCII)
is( norm("it\x{2019}s \x{201C}ok\x{201D}"), q{it's "ok"}, 'smart quotes' );
is( norm("a\x{2013}b\x{2014}c"), 'a-b-c', 'dashes' );
is( norm("wait\x{2026}"), 'wait...', 'ellipsis' );
is( norm("a\x{00A0}b"), 'a b', 'NBSP' );
is( norm('a [b] {c}'), 'a (b) (c)', 'brackets and braces' );
is( norm('a|b\\c'), 'a/b/c', 'pipe and backslash' );
is( norm('a^b~c'), 'abc', 'caret and tilde dropped' );
is( norm('<b>bold</b> text<br/>'), 'bold text', 'HTML tags dropped' );
is( norm("line1\n\n  line2\t\tline3"), 'line1 line2 line3', 'whitespace collapsed' );
is( norm("ok \x{1F600} done"), 'ok done', 'emoji dropped' );
is( norm("a\x{064E}\x{0628}c"), 'ac', 'Arabic letters and tashkeel dropped' );
is( norm("  x  "), 'x', 'trimmed' );
is( norm(undef), '', 'undef' );
is( norm("caf\xc3\xa9 ok"), 'caf ok', 'UTF-8 bytes decoded then non-ASCII dropped' );
like( norm( join '', map { chr } 1 .. 255 ), qr/^[\x20-\x7E]*$/, 'all of Latin-1 ends ASCII' );

# page budgets
is( $P->can('_budget')->(1), 160, '1 page = 160' );
is( $P->can('_budget')->(2), 306, '2 pages = 306' );
is( $P->can('_budget')->(7), 1071, '7 pages = 1071' );
is( $P->can('_pages')->(160), 1, '160 chars = 1 page' );
is( $P->can('_pages')->(161), 2, '161 chars = 2 pages' );
is( $P->can('_pages')->(306), 2, '306 chars = 2 pages' );
is( $P->can('_pages')->(307), 3, '307 chars = 3 pages' );

my $words = join ' ', map { 'word' . $_ } 1 .. 400;
for my $pages ( 1 .. 7 ) {
    my $budget = $P->can('_budget')->($pages);
    my $out = fit( $words, $pages );
    ok( length($out) <= $budget, "pages $pages: within budget" );
    like( $out, qr/\.\.\.$/, "pages $pages: ends with ..." );
    like( $out, qr/^[\x20-\x7E]*$/, "pages $pages: ASCII" );
    is( $P->can('_pages')->( length $out ), $pages, "pages $pages: uses exactly $pages page(s)" );
}

# word boundary
my $cut = fit( $words, 1 );
like( $cut, qr/^(?:word\d+ )*word\d+\.\.\.$/, 'cut at a word boundary' );

# boundaries
for my $n ( 159, 160 ) {
    is( fit( 'a' x $n, 1 ), 'a' x $n, "$n chars, 1 page: untouched" );
}
is( length( fit( 'a' x 161, 1 ) ), 160, '161 chars, 1 page: cut to 160' );
is( fit( 'a' x 306, 2 ), 'a' x 306, '306 chars, 2 pages: untouched' );
is( length( fit( 'a' x 307, 2 ) ), 306, '307 chars, 2 pages: cut to 306' );
like( fit( 'a' x 307, 2 ), qr/\.\.\.$/, 'long unbroken word still gets ...' );

# compose
is( comp( 'Subj', 'Body text', 1 ), 'Subj: Body text', 'SUBJECT: BODY' );
is( comp( 'Subj', '', 1 ), 'Subj', 'subject only' );
is( comp( '', 'Body', 1 ), 'Body', 'body only' );
my $c = comp( "[host] \x{2014} Disk", "Used: 91%\nMount: /home \x{2026}", 1 );
is( $c, '(host) - Disk: Used: 91% Mount: /home ...', 'compose normalises' );
like( comp( 'x' x 500, 'y' x 500, 1 ), qr/^[\x20-\x7E]{160}$/, 'compose caps at 160' );

done_testing;
