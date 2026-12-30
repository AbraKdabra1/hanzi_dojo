# variantes.pl cedict lista dictado vb vc lexico > dictado de variantes de lo que ningún modelo entendió
use strict; use warnings; use utf8; use open qw(:std :utf8); use FindBin; require "$FindBin::Bin/comun.pl"; our %q; my ($ce,$l,$d,$fb,$fc,$lex)=@ARGV; cedict($ce); lista($l); my ($B,$C)=(leer($fb,0),leer($fc,1)); my (%d,%s); open my $h,'<',$d or die; while(<$h>){ s/\r?\n//; my @f=split /\t/; $f[2]=~s/\.wav$//; $d{$f[2]}=\@f }
open $h,'<',$lex or die; while(<$h>){ $s{$2}=$1 if /^(\S) (\S)\r?$/ } die 'faltan signos' unless $s{','}&&$s{'…'}; print STDERR "signos: $s{','} $s{'…'}\n";
my $n=0; for my $w (sort keys %$B) { my ($id)=$w=~/^([^_]+)_/; next unless $C->{$w}&&$q{$id}&&$d{$w}; my ($m,$f,$t)=juzga($id,$B->{$w},$C->{$w}); next unless @$m; $n++; my ($v,$r,undef,$x)=@{$d{$w}};
  my $k=0; for (["$s{','}$x",1],["$s{'…'}$x",1],[$x,1.09],[$x,0.9],["$s{','}$x",1.09]) { $k++; printf "%d\t%.3f\t%s__%d.wav\t%s\n",$v,$r*$_->[1],$w,$k,$_->[0] } } print STDERR "$n por mejorar\n";
