# Qué se graba y con qué voz: una oración por texto, con la voz de quien la dice.
#   perl lista.pl oraciones.tsv > lista.tsv
# oraciones.tsv: id, unidad, quien, chino, silabas (JSON) y palabras (JSON), ver LEEME.md.
# Sale: id <tab> chino <tab> silabas <tab> palabras <tab> voz. Los ejemplos, que
# no los dice nadie, van alternando mujer y hombre.
use strict; use warnings; use utf8; binmode STDOUT,':utf8'; binmode STDERR,':utf8';
my %voz=('安安'=>'mujer','李老师'=>'maestra','弟弟'=>'nino','小高'=>'hombre','小王'=>'hombre','医生'=>'hombre');
my (%t,@orden); open(my $h,'<:utf8',$ARGV[0]) or die $!;
while(<$h>){ s/\r?\n$//; my ($id,undef,$quien,$c,$s,$p)=split /\t/;
  my $v=$quien eq '' ? '' : ($voz{$quien} or die "¿Qué voz lleva $quien?"); my $e=$t{$c};
  if (!$e) { $t{$c}={id=>$id,v=>$v,s=>$s,p=>$p}; push @orden,$c }
  elsif ($e->{s} ne $s) { die "$c se lee de dos formas" }
  elsif ($v ne '') { die "$c la dicen dos voces" if $e->{v} ne '' && $e->{v} ne $v; $e->{v}=$v } }
my $k=0; my %n;
for my $c (@orden) { my $e=$t{$c}; my $v=$e->{v}||($k++%2?'hombre':'mujer'); $n{$v}++; print join("\t",$e->{id},$c,@$e{qw(s p)},$v),"\n" }
# La frase de prueba de Ajustes › Voz (lib/widgets/ajuste_voz.dart).
print join("\t",'prueba','你好！你在哪儿？','["nǐ", "hǎo", "", "nǐ", "zài", "nǎr", "", ""]','[{"chino": "你好"}, {"chino": "你"}, {"chino": "在"}, {"chino": "哪儿"}]','mujer'),"\n";
print STDERR scalar(@orden)," oraciones: ",join(', ',map{"$_ $n{$_}"}sort keys %n),"\n";
