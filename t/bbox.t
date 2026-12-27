#!perl

# Tests that the left side bearings and the bounding boxes in the glyph headers still fit each
# other after an update, also where the bounding boxes in the original file were wrong.

use strict;
use warnings;

use Test::More tests => 4;
use Font::TTF::Font;

our $TODO;

my $testfont = read_all(Font::TTF::Font->open("t/testfont.ttf"));
my @outlines = outlines($testfont);
my $wrong_font = font_without_bearings($testfont);

my $font = update_table($wrong_font, "hmtx");
ok scalar(grep $_, @{$font->{'hmtx'}{'lsb'}}), "updating hmtx sets the real left side bearings";
$TODO = "glyphs that aren't dirty keep the bounding box from the file";
is differing_glyphs($font), "", "after updating hmtx, xMin and left side bearing are the same";
undef $TODO;
is_deeply [outlines($font)], \@outlines, "updating hmtx keeps the outlines and instructions";

$font = update_table($wrong_font, "head");
is differing_glyphs($font), "", "after updating only head, xMin and left side bearing are the same";

# Returns the file data of a font in which all glyphs claim an xMin and a left side bearing of 0.
sub font_without_bearings
{
    my ($font) = @_;

    $font->{'loca'}->glyphs_do(sub {
        $_[0]->read->{'xMin'} = 0;
        substr($_[0]{' DAT'}, 2, 2) = pack("n", 0);
    });
    $_ = 0 foreach @{$font->{'hmtx'}{'lsb'}};
    write_font($font);
}

sub update_table
{
    my ($data, $table) = @_;
    my $font = read_font($data);

    $font->{'loca'}->glyphs_do(sub { $_[0]->read_dat; });
    $font->{$table}->dirty;
    $font->update;
    read_font(write_font($font));
}

sub write_font
{
    my ($font) = @_;

    open my $out, "+>", \my $data or die $!;
    $font->out($out);
    $data;
}

sub read_font
{
    my ($data) = @_;

    open my $in, "<", \$data or die $!;
    read_all(Font::TTF::Font->open($in));
}

sub read_all
{
    my ($font) = @_;

    $font->tables_do(sub { $_[0]->read; });
    $font;
}

sub differing_glyphs
{
    my ($font) = @_;
    my $lsb = $font->{'hmtx'}{'lsb'};
    my @differing;

    $font->{'loca'}->glyphs_do(sub {
        push @differing, $_[1] if $_[0]->read->{'xMin'} != $lsb->[$_[1]];
    });
    "@differing";
}

# Returns the data of each glyph without its header, which has the bounding box.
sub outlines
{
    my ($font) = @_;

    map { $_ && substr($_->read->{' DAT'}, 10) } @{$font->{'loca'}{'glyphs'}};
}
