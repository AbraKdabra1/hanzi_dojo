# Lo común de cotejo: leer lo que oyó cada modelo y alinearlo con las sílabas.
use strict; use warnings; use utf8; use Unicode::Normalize; our (%lec,%q);
sub cedict { open my $h,'<:utf8',$_[0] or die; while(<$h>){ next unless /^(\S+) (\S+) \[([^\]]+)\]/; my($s,$p)=($2,lc $3); my @s=split//,$s; my @p=split / /,$p; next unless @s==@p; for(0..$#s){ my $q=$p[$_]; $q=~s/u:/ü/; $q=~s/\d//; $lec{$s[$_]}{$q}=1 } } }
sub sep { my $x=NFD(lc shift); my $t=$x=~/\x{304}/?1:$x=~/\x{301}/?2:$x=~/\x{30c}/?3:$x=~/\x{300}/?4:5; $x=~s/[\x{304}\x{301}\x{30c}\x{300}]//g; (NFC($x),$t) }
sub lista { open my $h,'<:utf8',$_[0] or die; while(<$h>){ s/\r?\n//; my @c=split/\t/; my @s=$c[2]=~/"([^"]*)"/g; my @t=split //,$c[1]; my @i=grep { $s[$_] ne '' && $s[$_] ne 'r' } 0..$#s; $q{$c[0]}=[$c[1],[map{[sep($s[$_])]} @i],[@t[@i]]] } }
# archivo de salida del modelo → nombre del wav (sin .wav) → lo que oyó
sub leer { my ($f,$han)=@_; my (%r,$id); open my $h,'<:utf8',$f or die; while(<$h>){ s/\r?\n//; if(m{/([^/]+)\.wav$}){ $id=$1; next } next unless /^\{ "text": "([^"]*)"/ && $id; my $t=$1; my ($k)=/"tokens": \[(.*?)\]/; if($han){ $r{$id}=[map{[$_]}$t=~/(\p{sc=Han})/g] } else { my ($i,@b)=(''); for($k=~/"([^"]*)"/g){ if(/^(?:zh|ch|sh|[bpmfdtnlgkhjqxrzcsyw])$/){$i=$_}else{push@b,[sep($i.$_)];$i=''} } $r{$id}=\@b } } \%r }
# Con «r» final (这儿, 会儿) los modelos escriben la sílaba con o sin ella, o solo «er»: no es un error.
sub igual { my($x,$y)=@_; my $s=$x->[0]; my $r=length $s>2&&$s=~s/r$//; @$y==1 ? ($lec{$y->[0]}{$s}?1:0) : ($s eq $y->[0] || "${s}r" eq $y->[0] || $r&&$y->[0] eq 'er') }
sub alinea { my($a,$b)=@_; my @d; $d[$_][0]=$_ for 0..@$a; $d[0][$_]=$_ for 0..@$b; for my$i(1..@$a){for my$j(1..@$b){ my $m=$d[$i-1][$j-1]+(igual($a->[$i-1],$b->[$j-1])?0:1); $m=$d[$i-1][$j]+1 if $d[$i-1][$j]+1<$m; $m=$d[$i][$j-1]+1 if $d[$i][$j-1]+1<$m; $d[$i][$j]=$m } } my($i,$j)=(scalar@$a,scalar@$b); my@r; while($i){ if($j&&$d[$i][$j]==$d[$i-1][$j-1]+(igual($a->[$i-1],$b->[$j-1])?0:1)){$r[$i-1]=$b->[$j-1];$i--;$j--}elsif($d[$i][$j]==$d[$i-1][$j]+1){$i--}else{$j--} } @r }
# id, lo de B, lo de C → [no entendidas por ninguno], fallos en total, tonos distintos (B)
sub juzga { my ($id,$b,$c)=@_; my ($txt,$e,$h)=@{$q{$id}}; my @x=alinea($e,$b); my @y=alinea($e,$c); my (@m,$f,$t); $f=0; $t=0;
  for (0..$#$e) { my $p=$x[$_]&&igual($e->[$_],$x[$_]); my $r=$y[$_]&&igual($e->[$_],$y[$_]); $f+=!$p; $f+=!$r; push @m,"$h->[$_] $e->[$_][0]>".($x[$_]?$x[$_][0]:'-').'/'.($y[$_]?$y[$_][0]:'-') unless $p||$r;
    $t++ if $p && $e->[$_][1]!=5 && $x[$_][1]!=$e->[$_][1] && $h->[$_]!~/[一不]/ }
  my $sobra=@$b+@$c-2*@$e; $f+=$sobra if $sobra>0; (\@m,$f,$t) }
1;
