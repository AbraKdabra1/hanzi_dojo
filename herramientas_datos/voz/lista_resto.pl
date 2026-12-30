# Lo demás que se graba: frases esenciales, guiones, libros y temas de «Leer» y las
# oraciones de ejemplo de cada carácter. Sale igual que lista.pl.
#   perl lista_resto.pl ya.tsv frases.tsv guiones.tsv parrafos.tsv ejemplos.tsv palabras.tsv vocabulario.tsv nombres.txt cedict_ts.u8 > lista.tsv
# ya.tsv: la lista del camino (lo que ya está ahí no se repite). Los demás, ver LEEME.md.
# Un guion lleva una voz por papel; un capítulo, una sola de principio a fin.
use strict; use warnings; use utf8; use Unicode::Normalize; binmode STDOUT,':utf8'; binmode STDERR,':utf8';
my ($ya,$ff,$fg,$fp,$fe,$fpal,$fvoc,$fnom,$fced)=@ARGV; my (%hay,%dic,%n,$max);
sub lee { my ($f,$que)=@_; open(my $h,'<:utf8',$f) or die "$f: $!"; while(<$h>){ s/\r?\n$//; $que->(split /\t/,$_,-1) if $_ ne "" } }
sub llano { my $s=NFD(lc shift); $s=~s/u\x{308}/v/g; $s=~s/[^a-z]//g; $s }
sub palabra { my ($c,$p)=@_; return unless $c=~/^\p{sc=Han}{2,}$/; $dic{$c}{llano($p)}=1; $max=length $c if !$max||length($c)>$max }
sub sale { my ($id,$c,$s,$p,$v,$de)=@_; return if $hay{$c}++; print join("\t",$id,$c,$s,$p,$v),"\n"; $n{"$de $v"}++ }
lee($ya,sub { $hay{$_[1]}=1 }); my @v=qw(mujer hombre); my $k=0;
lee($fpal,sub { palabra($_[0],$_[1]) });
lee($fvoc,sub { my $x=$_[0]; palabra($1,$2) while $x=~/"chino":\s*"([^"]*)",\s*"pinyin":\s*"([^"]*)"/g });
lee($fnom,sub { palabra($1,$2) if $_[0]=~/^\s*\*?\s*(\p{sc=Han}+)\s*\|\s*([^|]+)/ });
lee($fced,sub { return unless $_[0]=~/^\S+ (\p{sc=Han}{2,4}) \[([^\]]+)\]/; my ($c,$p)=($1,$2); $p=~s/u:/ü/g; palabra($c,$p) });
lee($ff,sub { my ($id,$c,$s,$p)=@_; sale($id,$c,$s,$p,$v[$k++%2],'frases') });
lee($fg,sub { my ($id,$papel,$c,$s,$p,$g)=@_; sale($id,$c,$s,$p,$v[($papel+$g)%2],'guiones') });
# Los párrafos no traen sus palabras: la partición con menos palabras del
# diccionario que se lean igual que en el texto.
sub parte { my ($c,$s)=@_; my @c=split //,$c; my @m=([0,0,[]]);
  for my $i (0..$#c) { my $a=$m[$i] or next; for my $l (1..($max<@c-$i?$max:@c-$i)) { my $w=join '',@c[$i..$i+$l-1];
      if ($l>1) { next unless $dic{$w} && $dic{$w}{llano(join '',@$s[$i..$i+$l-1])} } my ($x,$y)=($a->[0]+1,$a->[1]-$l*$l); my $b=$m[$i+$l];
      $m[$i+$l]=[$x,$y,[@{$a->[2]},$w]] if !$b || $x<$b->[0] || ($x==$b->[0] && $y<$b->[1]) } }
  grep { /\p{sc=Han}/ } @{$m[@c][2]} }
lee($fp,sub { my ($id,$libro,$cap,$orden,$c,$sj)=@_; my @s=$sj=~/"([^"]*)"/g; my @c=split //,$c; die "$id no cuadra" unless @s==@c; my $v=$v[($libro+$cap)%2];
  my ($de,$q)=(0,0);
  for my $i (0..$#c) { my $fin=$i==$#c; # se corta después del punto y de las comillas que lo cierran
    if (!$fin) { next unless substr($c,$de,$i-$de+1)=~/[。！？…][”’」』）》]*$/ && $c[$i+1]!~/[。！？…”’」』）》，、；：—]/;
      next if $c[$i]=~/[”’」』]/ && $c[$i+1]!~/[“‘「『]/ && $i-$de<45 } # “……？”他问。
    my $o=substr($c,$de,$i-$de+1); my @t=@s[$de..$i];
    sale($id.chr(97+$q++),$o,'['.join(', ',map{qq("$_")}@t).']','['.join(', ',map{qq({"chino": "$_"})}parte($o,\@t)).']',$v,$libro<8?'libros':'temas') if $o=~/\p{sc=Han}/;
    $de=$i+1 } });
lee($fe,sub { my ($id,$c,$s,$p)=@_; sale($id,$c,$s,$p,$v[$k++%2],'ejemplos') });
print STDERR join(', ',map{"$_ $n{$_}"}sort keys %n),"\n";
