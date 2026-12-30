# Qué se graba y con qué voz: una oración por texto, con la voz de quien la dice.
#   perl lista.pl oraciones.tsv > lista.tsv
# oraciones.tsv: id, unidad, lectura, quien, chino, silabas (JSON) y palabras (JSON), ver LEEME.md.
# Sale: id <tab> chino <tab> silabas <tab> palabras <tab> voz. Los ejemplos, que
# no los dice nadie, van alternando mujer y hombre; cada lectura, con una sola voz.
use strict; use warnings; use utf8; binmode STDOUT,':utf8'; binmode STDERR,':utf8';
my %voz=('安安'=>'mujer','客服'=>'mujer','职员'=>'mujer','记者'=>'mujer','服务员'=>'muchacha',
  '李老师'=>'maestra','妈妈'=>'maestra','大夫'=>'maestra','阿姨'=>'senora','姥姥'=>'senora','弟弟'=>'nino',
  '小高'=>'hombre','小王'=>'joven','导游'=>'joven','大爷'=>'mayor','长辈'=>'mayor',
  map { $_=>'grave' } qw(大卫 医生 经理 爸爸 房东 保安 警察 司机 主持人));
my %otra=('510 医生'=>'maestra'); # en esa unidad es doctora
my (%t,@orden,%reparto); open(my $h,'<:utf8',$ARGV[0]) or die $!;
while(<$h>){ s/\r?\n$//; my ($id,$u,$lectura,$quien,$c,$s,$p)=split /\t/;
  my $v=$quien ne '' ? $otra{"$u $quien"}||$voz{$quien}||die "¿Qué voz lleva $quien?" : $lectura ? ($u%2?'mujer':'hombre') : '';
  if ($quien ne '') { my $q=$reparto{"$u $v"}//=$quien; die "En la unidad $u, $q y $quien suenan igual" if $q ne $quien }
  my $e=$t{$c};
  if (!$e) { $t{$c}={id=>$id,v=>$v,s=>$s,p=>$p}; push @orden,$c }
  elsif ($e->{s} ne $s) { die "$c se lee de dos formas" }
  elsif ($v ne '') { die "$c la dicen dos voces" if $e->{v} ne '' && $e->{v} ne $v; $e->{v}=$v } }
my $k=0; my %n;
for my $c (@orden) { my $e=$t{$c}; my $v=$e->{v}||($k++%2?'hombre':'mujer'); $n{$v}++; print join("\t",$e->{id},$c,@$e{qw(s p)},$v),"\n" }
# La frase de prueba de Ajustes › Voz (lib/widgets/ajuste_voz.dart).
print join("\t",'prueba','你好！你在哪儿？','["nǐ", "hǎo", "", "nǐ", "zài", "nǎr", "", ""]','[{"chino": "你好"}, {"chino": "你"}, {"chino": "在"}, {"chino": "哪儿"}]','mujer'),"\n";
print STDERR scalar(@orden)," oraciones: ",join(', ',map{"$_ $n{$_}"}sort keys %n),"\n";
