# Del pinyin de la app a lo que Kokoro entiende, sílaba por sílaba.
#   perl dictado.pl entrada.tsv voces lexico.txt lista.tsv
# entrada: nombre <tab> chino <tab> silabas (JSON) <tab> palabras (JSON)
# voces:   nombre=número:velocidad,… (si el renglón trae una quinta columna, solo esa voz)
# Cada sonido se cambia por un carácter prestado que en el léxico vale justo
# ese sonido: así Kokoro no adivina lecturas ni parte la oración en las comas.
use strict; use warnings; use utf8; use Unicode::Normalize; use Encode;
binmode $_, ':utf8' for *STDOUT, *STDERR;
my %Z=(b=>'ㄅ',p=>'ㄆ',m=>'ㄇ',f=>'ㄈ',d=>'ㄉ',t=>'ㄊ',n=>'ㄋ',l=>'ㄌ',g=>'ㄍ',k=>'ㄎ',h=>'ㄏ',j=>'ㄐ',q=>'ㄑ',x=>'ㄒ',zh=>'ㄓ',ch=>'ㄔ',sh=>'ㄕ',r=>'ㄖ',z=>'ㄗ',c=>'ㄘ',s=>'ㄙ',
 a=>'ㄚ',o=>'ㄛ',e=>'ㄜ',ie=>'ㄝ',ai=>'ㄞ',ei=>'ㄟ',ao=>'ㄠ',ou=>'ㄡ',an=>'ㄢ',en=>'ㄣ',ang=>'ㄤ',eng=>'ㄥ',er=>'ㄦ',i=>'ㄧ',u=>'ㄨ',v=>'ㄩ',ii=>'ㄭ',iii=>'十',ve=>'月',ia=>'压',ian=>'言',iang=>'阳',iao=>'要',in=>'阴',ing=>'应',iong=>'用',iou=>'又',ong=>'中',ua=>'穵',uai=>'外',uan=>'万',uang=>'王',uei=>'为',uen=>'文',ueng=>'瓮',uo=>'我',van=>'元',vn=>'云');
my %P=('，'=>',','、'=>',','。'=>'.','？'=>'?','！'=>'!','；'=>';','：'=>':','…'=>'…','“'=>'“','”'=>'”','《'=>'“','》'=>'”','—'=>'—',
 ','=>',','.'=>'.','?'=>'?','!'=>'!','「'=>'“','」'=>'”','『'=>'“','』'=>'”');
my %L=(C=>[['ㄙ','ㄟ'],1],T=>[['ㄊ','ㄧ'],1]); # las letras de CT, como se dicen en chino

sub base_tono { my $s=lc shift; $s=NFD($s); my $t=5;
  $t=1 if $s=~s/\x{304}//; $t=2 if $s=~s/\x{301}//; $t=3 if $s=~s/\x{30C}//; $t=4 if $s=~s/\x{300}//; $s=~s/u\x{308}/v/g; $s=~s/[^a-zv]//g; ($s,$t) }

sub partes { my ($s)=@_; # sílaba sin tono → símbolos
  my ($ini,$fin);
  if ($s eq 'er') { return ('ㄦ') }
  if ($s=~/^n?g?$/) { return ('ㄣ') } # 嗯
  if ($s=~/^y(.*)$/) { my $r=$1; $ini=''; $fin= $r=~/^u(.*)$/ ? "v$1" : $r=~/^i/ ? $r : "i$r"; $fin='iou' if $fin eq 'iou'||$fin eq 'iu'; $fin='iong' if $r eq 'ong'; }
  elsif ($s=~/^w(.*)$/) { my $r=$1; $ini=''; $fin= $r eq 'u' ? 'u' : "u$r"; $fin='uei' if $fin eq 'uei'; $fin='uen' if $fin eq 'uen'; }
  elsif ($s=~/^(zh|ch|sh|[bpmfdtnlgkhjqxrzcs])(.+)$/) { ($ini,$fin)=($1,$2); }
  else { ($ini,$fin)=('',$s) }
  if ($ini=~/^[jqx]$/ && $fin=~/^u/) { $fin=~s/^u/v/ }
  $fin='ve' if $fin eq 'ue'; $fin='iou' if $fin eq 'iu'; $fin='uei' if $fin eq 'ui'; $fin='uen' if $fin eq 'un';
  if ($fin eq 'i') { $fin='iii' if $ini=~/^(zh|ch|sh|r)$/; $fin='ii' if $ini=~/^[zcs]$/ }
  my @r; for ($ini,$fin) { next if $_ eq ''; die "sin símbolo: $s → $_" unless $Z{$_}; push @r,$Z{$_} } @r }

my ($entrada,$voces,$flex,$flista)=@ARGV; my (%prestado,@lex); my $sig=0x4E00;
sub presta { my $k=shift; $prestado{$k} //= do { my $c=chr($sig++); push @lex,"$c $k"; $c } }
open(my $h,'<:utf8',$entrada) or die; open(my $o,'>:utf8',$flista) or die;
my @voces = map { /^(.+?)=(\d+):([\d.]+)$/ or die $_; [$1,$2,$3] } split /,/, $voces;
while (<$h>) { s/\r?\n$//; my ($n,$chino,$sj,$pj,$suya)=split /\t/; next unless $sj;
  my @s = $sj=~/"([^"]*)"/g; my @c=split //,$chino; my @w; { my $x=$pj; push @w,$1 while $x=~/"chino":\s*"([^"]*)"/g }
  die "$n: ".@s." sílabas, ".@c." caracteres" unless @s==@c;
  # de qué palabra es cada carácter
  my (@pal,$k); $k=0; my $i=0;
  while ($i<@c) { if ($k<@w && substr($chino,$i,length $w[$k]) eq $w[$k]) { $pal[$_]=$k for $i..$i+length($w[$k])-1; $i+=length $w[$k]; $k++ } else { $pal[$i++]=undef } }
  # sílabas: [símbolos, tono, palabra, carácter, erizada]; la puntuación, sola
  my @x;
  for $i (0..$#c) {
    if ($s[$i] eq '' && $L{$c[$i]}) { push @x,{s=>$L{$c[$i]}[0],t=>$L{$c[$i]}[1],w=>$pal[$i]//-1-$i,c=>$c[$i]}; next }
    if ($s[$i] eq '') { push @x,{p=>$P{$c[$i]}} if $P{$c[$i]}; next }
    if ($s[$i] eq 'r') { $x[-1]{r}=1; next }
    my ($b,$t)=base_tono($s[$i]); my $r=0; if ($b=~/^(?!er$)(.+)r$/) { $b=$1; $r=1 }
    push @x,{s=>[partes($b)],t=>$t,w=>$pal[$i]//-1-$i,c=>$c[$i],r=>$r};
  }
  # 不 y 一
  for $i (0..$#x) { my $e=$x[$i]; next unless $e->{s}; my $d=$x[$i+1]; my $a=$i?$x[$i-1]:undef; my $sd=$d&&$d->{s};
    # Se parte del tono de diccionario: algunos textos ya traen escrito el cambio (yì tiáo).
    if ($e->{c} eq '一') { $e->{t}=1 } elsif ($e->{c} eq '不' && $e->{t}==2) { $e->{t}=4 }
    if ($e->{c} eq '不' && $sd) { if ($a&&$a->{s}&&$a->{c} eq $d->{c}) { $e->{t}=5 } elsif ($d->{t}==4) { $e->{t}=2 } }
    if ($e->{c} eq '一' && $sd) {
      next if $d->{c}=~/[一二三四五六七八九十月号零〇]/ || ($a&&$a->{s}&&$a->{c}=~/[第十期零〇一二三四五六七八九]/);
      next if $d->{c} eq '日' && $a && $a->{s} && $a->{c} eq '月'; # 一月一日, pero 日复一日
      # Al final de palabra no cambia: 唯一的, 万一下雨, 周一上午 (sí en 一万一千).
      next if $a&&$a->{s}&&$a->{w}==$e->{w}&&$d->{w}!=$e->{w}&&$a->{c}=~/[统唯万单专周逐之初拜合不]/;
      if ($a&&$a->{s}&&$a->{c} eq $d->{c}) { $e->{t}=5; next }
      $e->{t} = ($d->{t}==4 || $d->{c} eq '个') ? 2 : 4;
    } }
  # tercero + tercero: primero dentro de cada palabra; luego entre palabras
  my @o=map { $_->{t}//0 } @x;
  for $i (reverse 0..$#x-1) { next unless $x[$i]{s}&&$x[$i+1]{s}; next unless $o[$i]==3&&$o[$i+1]==3; my $misma=$x[$i]{w}==$x[$i+1]{w};
    $x[$i]{t}=2 if $misma || $x[$i+1]{t}==3 }
  my $t=''; my $antes;
  for my $e (@x) { if ($e->{p}) { $t.=presta($e->{p}); $antes=undef; next }
    $t.=presta('/') if defined $antes && $antes!=$e->{w}; $antes=$e->{w};
    $t.=presta(join ' ',@{$e->{s}},($e->{r}?'R':()),$e->{t}) }
  my $ver=join '',map { $_->{p}//(join('',@{$_->{s}}).($_->{r}?'R':'').$_->{t}) } @x; print "$n\t$chino\t$ver\n" if $ENV{VER};
  print $o "$_->[1]\t$_->[2]\t${n}_$_->[0].wav\t$t\n" for grep { !$suya || $_->[0] eq $suya } @voces;
}
open(my $l,'>:utf8',$flex) or die; print $l "$_\n" for @lex;
