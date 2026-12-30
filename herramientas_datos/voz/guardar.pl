# Pone en la app las oraciones ya convertidas a Opus.
#   perl guardar.pl lista.tsv <carpeta de los .opus> <raíz del proyecto>
# El archivo se llama según su contenido: si una oración se vuelve a grabar,
# cambia de nombre y ningún teléfono sigue tocando la copia anterior.
use strict; use warnings; use utf8; use Digest::MD5 'md5_hex'; binmode STDOUT,':utf8';
my ($lista,$de,$raiz)=@ARGV; my $a="$raiz/assets/audio/oraciones"; mkdir $a; my (%van,@l,$peso);
open(my $h,'<:utf8',$lista) or die $!;
while(<$h>){ chomp; my ($id,$c,$s,undef,$v)=split /\t/; open(my $o,'<:raw',"$de/$id.opus") or die "$id: $!"; local $/; my $b=<$o>; die "$id no es Opus" unless $b=~/^OggS.{24}OpusHead/s;
  my $n=substr md5_hex($b),0,8; die "$id: nombre repetido" if $van{$n}++; $peso+=length $b; open(my $w,'>:raw',"$a/$n.opus") or die $!; print $w $b; close $w or die $!;
  push @l,join("\t",$n,$c,join(' ',map { $_ eq '' ? '-' : $_ } $s=~/"([^"]*)"/g),$v) }
for my $f (glob("\"$a/*.opus\"")) { my ($n)=$f=~m{([^/\\]+)\.opus$}; unlink $f unless $van{$n} }
open(my $w,'>:raw:utf8',"$raiz/assets/audio/oraciones.txt") or die $!;
print $w "# Oraciones completas con voz sintética (herramientas_datos/voz/): archivo, oración, sílabas y voz.\n",map { "$_\n" } @l; close $w or die $!;
printf "%d oraciones, %.1f MB\n",scalar @l,$peso/1e6;
