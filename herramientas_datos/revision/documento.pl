#!/usr/bin/perl
# El documento de Word con el que alguien que habla chino revisa las oraciones
# de un nivel del camino: instrucciones en chino y en español, y por unidad una
# tabla con el chino, el pinyin, el español y una columna para corregir.
#
#   perl herramientas_datos/revision/documento.pl NIVEL CARPETA VERSIÓN
#
# Deja en CARPETA las partes del .docx (que es un ZIP); para armarlo, en
# PowerShell:  herramientas_datos/revision/armar.ps1 CARPETA SALIDA.docx
#
# El número de cada oración (3.07) es la unidad y su lugar en ella, en el orden
# de `oraciones.id`: con él se encuentra lo que se corrigió.
use strict;
use warnings;
use utf8;
use open qw(:std :encoding(UTF-8));

@ARGV == 3 or die "uso: documento.pl NIVEL CARPETA VERSIÓN\n";
my ($nivel, $carpeta, $version) = @ARGV;
my $base = $0 =~ s{[^/\\]*$}{}r . '../../assets/db/contenido.db';

sub consulta {
    open my $f, '-|:encoding(UTF-8)', 'sqlite3', '-readonly', '-separator', "\x1f", $base, $_[0] or die "sqlite3: $!";
    my @r = map { chomp; s/\r$//; [split /\x1f/, $_, -1] } <$f>;
    close $f or die 'sqlite3 falló';
    return @r;
}

my @unidades = consulta("select id, numero, titulo_es, dialogo_es, ifnull(lectura_es,'') from unidades where nivel=$nivel order by numero");
my %oraciones;
push @{ $oraciones{ $_->[0] } }, $_
    for consulta("select o.unidad_id, o.lectura, o.quien, o.chino, o.pinyin, o.espanol from oraciones o join unidades u on u.id=o.unidad_id where u.nivel=$nivel order by o.id");
my $total = 0;
$total += @$_ for values %oraciones;
@unidades && $total or die "No hay oraciones de HSK $nivel\n";
my $lecturas = grep { $_->[4] ne '' } @unidades;

# ── Piezas de Word ──────────────────────────────────────────────────────────

my $GRIS = '6B665F';
my $ROJO = '9E1F3D';

sub esc { my $t = shift; $t =~ s/&/&amp;/g; $t =~ s/</&lt;/g; $t =~ s/>/&gt;/g; $t }

# Un texto, con el chino marcado como chino para que Word use su letra.
sub texto {
    my ($t, $tam, %o) = @_;
    my $xml = '';
    for my $p (split /((?:[\p{sc=Han}\x{3000}-\x{303F}\x{FF00}-\x{FFEF}]|(?<=\p{sc=Han})[“”‘’…—·]+(?=\p{sc=Han}))+)/, $t) {
        next if $p eq '';
        my $han = $p =~ /[\p{sc=Han}\x{3000}-\x{303F}\x{FF00}-\x{FFEF}]/;
        $xml .= '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:cs="Calibri" w:eastAsia="Microsoft YaHei"'
            . ($han ? ' w:hint="eastAsia"' : '') . '/>'
            . ($o{negrita} ? '<w:b/>' : '')
            . ($o{color} ? qq(<w:color w:val="$o{color}"/>) : '')
            . qq(<w:sz w:val="$tam"/><w:szCs w:val="$tam"/>)
            . ($han ? '<w:lang w:val="es-MX" w:eastAsia="zh-CN"/>' : '')
            . '</w:rPr><w:t xml:space="preserve">' . esc($p) . '</w:t></w:r>';
    }
    return $xml;
}

sub parrafo { my ($xml, $despues, $junto) = @_;
    return '<w:p><w:pPr>' . ($junto ? '<w:keepNext/>' : '') . qq(<w:spacing w:before="0" w:after="$despues"/></w:pPr>$xml</w:p>) }
sub titulo { my ($estilo, $t, $tam) = @_; return qq(<w:p><w:pPr><w:pStyle w:val="$estilo"/></w:pPr>) . texto($t, $tam, negrita => 1) . '</w:p>' }

# Un renglón en chino y, abajo, lo mismo en español.
sub doble { my ($zh, $es) = @_; return parrafo(texto($zh, 23), 20, 1) . parrafo(texto($es, 20, color => $GRIS), 110) }

my @ANCHO = (740, 3500, 2900, 2780);

sub celda { my ($i, $xml, $fondo) = @_;
    return qq(<w:tc><w:tcPr><w:tcW w:w="$ANCHO[$i]" w:type="dxa"/>) . ($fondo ? qq(<w:shd w:val="clear" w:color="auto" w:fill="$fondo"/>) : '') . "</w:tcPr>$xml</w:tc>" }

sub tabla {
    my @filas = @_;
    my $xml = '<w:tbl><w:tblPr><w:tblW w:w="9920" w:type="dxa"/><w:tblBorders>'
        . join('', map { qq(<w:$_ w:val="single" w:sz="4" w:space="0" w:color="C9C4BC"/>) } qw(top left bottom right insideH insideV))
        . '</w:tblBorders><w:tblLayout w:type="fixed"/><w:tblCellMar><w:top w:w="50" w:type="dxa"/><w:left w:w="90" w:type="dxa"/>'
        . '<w:bottom w:w="50" w:type="dxa"/><w:right w:w="90" w:type="dxa"/></w:tblCellMar></w:tblPr><w:tblGrid>'
        . join('', map { qq(<w:gridCol w:w="$_"/>) } @ANCHO) . '</w:tblGrid>';
    my @cabeza = ('号', '中文', 'Español', '你会怎么说？ · Tu corrección');
    $xml .= '<w:tr><w:trPr><w:cantSplit/><w:tblHeader/></w:trPr>'
        . join('', map { celda($_, parrafo(texto($cabeza[$_], 18, negrita => 1), 0), 'EFEAE2') } 0 .. 3) . '</w:tr>';
    for my $f (@filas) {
        my ($numero, $quien, $chino, $pinyin, $espanol) = @$f;
        $xml .= '<w:tr><w:trPr><w:cantSplit/></w:trPr>'
            . celda(0, parrafo(texto($numero, 17, color => $GRIS), 0))
            . celda(1, parrafo(($quien ne '' ? texto("$quien：", 22, negrita => 1, color => $ROJO) : '') . texto($chino, 27), 0)
                . parrafo(texto($pinyin, 18, color => $GRIS), 0))
            . celda(2, parrafo(texto($espanol, 20), 0))
            . celda(3, parrafo('', 0)) . '</w:tr>';
    }
    return "$xml</w:tbl>" . parrafo('', 60);
}

# ── El documento ────────────────────────────────────────────────────────────

my $n = @unidades;
my $sabe_zh = $nivel == 1 ? '刚开始学' : '学完了 HSK ' . ($nivel - 1);
my $sabe_es = $nivel == 1 ? 'empiezan desde cero' : 'ya terminaron HSK ' . ($nivel - 1);
my $hasta_zh = $nivel == 1 ? '只能用 HSK 1 的词' : "只能用 HSK 1 到 HSK $nivel 的词";
my $hasta_es = $nivel == 1 ? 'solo usan palabras de HSK 1' : "solo usan palabras de HSK 1 a HSK $nivel";

my $x = titulo('Title', '请帮我看看这些中文', 40)
    . parrafo(texto("Revisión del chino de HSK $nivel · Meizi Hanzi 梅字 · $version", 20, color => $GRIS), 200)
    . doble("谢谢你帮忙！这里有 $n 课，一共 $total 个句子。它们在一个学中文的应用里，用的人说西班牙语，$sabe_zh。",
        "¡Gracias por ayudarme! Aquí hay $n unidades con $total oraciones. Son de una app para aprender chino. Las personas que la usan hablan español y $sabe_es.")
    . titulo('Heading1', '要看什么 · Qué revisar', 28)
    . doble('1. 自然吗？平时说话，人们会这样说吗？', '¿Suena natural? ¿La gente habla así?')
    . doble('2. 词和语法对吗？', '¿Las palabras y la gramática están bien?')
    . doble('3. 拼音对吗？', '¿El pinyin está bien?')
    . doble('4. 西班牙语的意思和中文一样吗？不确定就不用写。', '¿El español dice lo mismo que el chino? Si no sabes, déjalo así.')
    . titulo('Heading1', '怎么写 · Cómo marcarlo', 28)
    . doble('• 没问题：空着，什么都不用写。', 'Está bien: no escribas nada.')
    . doble('• 有问题：在最后一栏写你会怎么说。', 'Suena mal: en la última columna, escribe cómo lo dirías tú.')
    . doble('• 不确定：写一个“？”。', 'No estás segura: escribe «？».')
    . doble('• 看完一课，把“还没看”改成“看完了”。', 'Cuando termines una unidad, cambia «还没看» por «看完了».')
    . titulo('Heading1', '别担心 · No te preocupes', 28)
    . doble("句子不难，因为$hasta_zh。简单没关系，听起来奇怪的才要改。",
        "Las oraciones son sencillas, porque $hasta_es. Sencillo está bien; cambia solo lo que suena raro.")
    . doble('拼音写的是原来的声调：“不”都写 bù，“一”都写 yī，这个不用改。',
        'El pinyin lleva el tono original: 不 siempre es bù y 一 siempre es yī. Eso no hay que cambiarlo.')
    . doble('不用一次看完，一天看一两课就很好。', 'No tienes que terminar hoy. Una o dos unidades al día está muy bien.');

for my $u (@unidades) {
    my ($id, $num, $tit, $dialogo, $lectura) = @$u;
    my (@ejemplos, @dialogo, @lectura);
    my $i = 0;
    for my $o (@{ $oraciones{$id} }) {
        my (undef, $es_lectura, $quien, $chino, $pinyin, $espanol) = @$o;
        push @{ $es_lectura ? \@lectura : $quien ne '' ? \@dialogo : \@ejemplos },
            [sprintf('%d.%02d', $num, ++$i), $quien, $chino, $pinyin, $espanol];
    }
    @ejemplos && @dialogo && (@lectura > 0) == ($lectura ne '') or die "La unidad $id no trae lo que se espera\n";
    $x .= titulo('Heading1', "第 $num 课 · Unidad $num: $tit", 30)
        . titulo('Heading2', '例句 · Ejemplos', 22) . tabla(@ejemplos)
        . titulo('Heading2', "对话 · Diálogo: $dialogo", 22) . tabla(@dialogo);
    $x .= titulo('Heading2', "短文 · Lectura: $lectura", 22) . tabla(@lectura) if @lectura;
    $x .= parrafo(texto("第 $num 课：", 22, negrita => 1) . texto('还没看', 22), 160);
}

$x .= titulo('Heading1', '最后 · Para terminar', 30);
my $q = 0;
for ([$lecturas ? ('对话里的人说话自然吗？短文呢？', '¿Las personas de los diálogos hablan de forma natural? ¿Y las lecturas?')
            : ('对话里的人说话自然吗？', '¿Las personas de los diálogos hablan de forma natural?')],
    ['哪几课最奇怪？为什么？', '¿Qué unidades te parecieron más raras? ¿Por qué?'],
    ['你还想说什么？', '¿Quieres decir algo más?']) {
    $q++;
    $x .= parrafo(texto("$q. $_->[0]", 23, negrita => 1), 20, 1) . parrafo(texto($_->[1], 20, color => $GRIS), 40, 1) . parrafo(texto('→ ', 22), 200);
}

my $W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
my $R = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
my $P = 'http://schemas.openxmlformats.org/package/2006';
my $T = 'application/vnd.openxmlformats-officedocument.wordprocessingml';
my $XML = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';

sub guardar { my ($donde, $t) = @_; open my $f, '>:raw:encoding(UTF-8)', "$carpeta/$donde" or die "$carpeta/$donde: $!"; print $f $XML, $t; close $f }
mkdir $_ for $carpeta, "$carpeta/_rels", "$carpeta/word", "$carpeta/word/_rels";

sub estilo { my ($id, $nombre, $formato, $letra) = @_;
    return qq(<w:style w:type="paragraph" w:styleId="$id"><w:name w:val="$nombre"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/>$formato</w:pPr><w:rPr><w:b/><w:sz w:val="$letra"/></w:rPr></w:style>) }

guardar('[Content_Types].xml', qq(<Types xmlns="$P/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="$T.document.main+xml"/><Override PartName="/word/styles.xml" ContentType="$T.styles+xml"/><Override PartName="/word/footer1.xml" ContentType="$T.footer+xml"/></Types>));
guardar('_rels/.rels', qq(<Relationships xmlns="$P/relationships"><Relationship Id="rId1" Type="$R/officeDocument" Target="word/document.xml"/></Relationships>));
guardar('word/_rels/document.xml.rels', qq(<Relationships xmlns="$P/relationships"><Relationship Id="rId1" Type="$R/styles" Target="styles.xml"/><Relationship Id="rId2" Type="$R/footer" Target="footer1.xml"/></Relationships>));
guardar('word/footer1.xml', qq(<w:ftr xmlns:w="$W"><w:p><w:pPr><w:jc w:val="center"/></w:pPr><w:r><w:fldChar w:fldCharType="begin"/></w:r><w:r><w:instrText xml:space="preserve"> PAGE </w:instrText></w:r><w:r><w:fldChar w:fldCharType="end"/></w:r></w:p></w:ftr>));
guardar('word/styles.xml', qq(<w:styles xmlns:w="$W"><w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:cs="Calibri" w:eastAsia="Microsoft YaHei"/><w:sz w:val="21"/><w:lang w:val="es-MX" w:eastAsia="zh-CN"/></w:rPr></w:rPrDefault></w:docDefaults><w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style>)
    . estilo('Title', 'Title', '<w:spacing w:before="0" w:after="60"/>', 40)
    . estilo('Heading1', 'heading 1', '<w:spacing w:before="320" w:after="100"/><w:outlineLvl w:val="0"/>', 30)
    . estilo('Heading2', 'heading 2', '<w:spacing w:before="120" w:after="60"/><w:outlineLvl w:val="1"/>', 22)
    . '</w:styles>');
guardar('word/document.xml', qq(<w:document xmlns:w="$W" xmlns:r="$R"><w:body>$x<w:sectPr><w:footerReference w:type="default" r:id="rId2"/><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1000" w:right="990" w:bottom="1000" w:left="990" w:header="500" w:footer="500" w:gutter="0"/></w:sectPr></w:body></w:document>));
print "HSK $nivel: $n unidades, $total oraciones, $lecturas lecturas\n";
