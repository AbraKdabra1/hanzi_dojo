# ¿El modelo recibió justo lo dictado, y todas quedaron grabadas con un ritmo normal?
#   perl comprobar.pl tokens.txt lexico.txt lista.tsv dictado.tsv <carpeta de los .wav> registro.txt…
# registro.txt: lo que imprime hablar.exe con DETALLE=1.
use strict; use warnings; use utf8; binmode STDOUT,':utf8';
my ($ftok,$flex,$flista,$fdic,$dir,@reg)=@ARGV; my (%tok,%lex,%sil,@mal);
{ open(my $h,'<:utf8',$ftok) or die; while(<$h>){ s/\r?\n$//; $tok{$1}=$2 if /^(.+?) (\d+)$/ } }
{ open(my $h,'<:utf8',$flex) or die; while(<$h>){ chomp; my ($c,@s)=split / /; $lex{$c}=join ' ',map { $tok{$_} // die "sin número: $_" } @s } }
{ open(my $h,'<:utf8',$flista) or die; while(<$h>){ chomp; my ($id,undef,$s)=split /\t/; $sil{$id}=grep { $_ ne '' && $_ ne 'r' } $s=~/"([^"]*)"/g } }
my %visto; for my $f (@reg) { open(my $h,'<:raw',$f) or die; my $de=0; while(<$h>){ if (/ConvertTextToTokenIds/) { $de=1 } elsif ($de) { s/\s+$//; $visto{$_}++; $de=0 } } }
my ($n,$ok)=(0,0); my @r;
open(my $h,'<:utf8',$fdic) or die; while(<$h>){ chomp; my (undef,undef,$wav,$t)=split /\t/; $n++; my ($id,$v)=$wav=~/^(.+)_(\w+)\.wav$/;
  my $esp='0 '.join(' ',map { $lex{$_} } split //,$t).' 0'; $visto{$esp} ? $ok++ : push @mal,"$id: el modelo no recibió $esp";
  open(my $w,'<:raw',"$dir/$wav") or do { push @mal,"$id: no está grabada"; next }; local $/; my $b=<$w>; my $s=(length($b)-44)/2/unpack('V',substr $b,24,4); push @r,[$id,$v,$s/$sil{$id}] }
print "$ok de $n llegaron igual que se dictaron\n"; print "$_\n" for @mal;
my %v; push @{$v{$_->[1]}},$_ for @r; for my $v (sort keys %v) { my @x=sort { $a->[2]<=>$b->[2] } @{$v{$v}}; printf "%s: %d, de %.2f s por sílaba (%s) a %.2f (%s), a la mitad %.2f\n",$v,scalar @x,$x[0][2],$x[0][0],$x[-1][2],$x[-1][0],$x[@x/2][2] }
exit(@mal?1:0);
