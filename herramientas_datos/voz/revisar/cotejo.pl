# cotejo.pl cedict lista vb vc : qué sílabas no entendió ninguno de los dos modelos
use strict; use warnings; use utf8; use open qw(:std :utf8); use FindBin; require "$FindBin::Bin/comun.pl"; our %q; my ($ce,$l,$fb,$fc)=@ARGV; cedict($ce); lista($l); my ($B,$C)=(leer($fb,0),leer($fc,1)); my ($n,$s,$mal,$to)=(0,0,0,0); my @r;
for my $w (sort keys %$B) { my ($id)=$w=~/^([^_]+)_/; next unless $C->{$w}&&$q{$id}; my ($m,$f,$t)=juzga($id,$B->{$w},$C->{$w}); $n++; $s+=@{$q{$id}[1]}; $mal+=@$m; $to+=$t; push @r,"$w $q{$id}[0] | ".join(', ',@$m)."\n" if @$m }
printf "%d grabaciones, %d sílabas: oídas %.2f%%; con otro tono, %.1f%%\n",$n,$s,100*(1-$mal/$s),100*$to/$s; print @r;
