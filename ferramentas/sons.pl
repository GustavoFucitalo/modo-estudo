# Gera sons/transicao.wav e sons/espada.wav só com matemática: nenhum áudio de terceiros.
# Uso, na pasta do projeto: perl ferramentas/sons.pl
use strict; use warnings;
my $R = 44100; my $PI2 = 6.283185307;
srand(7);

sub ruido { rand(2) - 1 }
sub sino { my ($t, $centro, $antes, $depois) = @_; my $d = ($t - $centro) / ($t < $centro ? $antes : $depois); exp(-$d * $d) }

# Filtro passa-faixa que aceita mudar de frequência a cada amostra.
sub filtro { my ($baixa, $faixa) = (0, 0); sub { my ($x, $f, $q) = @_; my $k = 2 * sin($PI2 * $f / $R / 2); $baixa += $k * $faixa; my $alta = $x - $baixa - $q * $faixa; $faixa += $k * $alta; $faixa } }

# Eco curto e escuro, diferente em cada lado.
sub sala { my ($s, $peso, @atrasos) = @_; my @o = @$s; for my $a (@atrasos) { my @l = (0) x @o; my $m = 0; for my $i (int($a * $R) .. $#o) { my $v = $s->[$i - int($a * $R)] + .55 * $l[$i - int($a * $R)]; $m += .25 * ($v - $m); $l[$i] = $m; $o[$i] += $peso * $m } } \@o }

sub gravar {
    my ($nome, $pico, $e, $d, $emenda) = @_; my $m = 0; for (@$e, @$d) { $m = abs if abs > $m }
    my $n = @$e; my $dados = '';
    for my $i (0 .. $n - 1) { my $g = $emenda ? 1 : $i > $n - 2205 ? ($n - 1 - $i) / 2205 : $i < 88 ? $i / 88 : 1; $dados .= pack 's<2', map { int($_ / $m * $pico * 32767 * $g) } $e->[$i], $d->[$i] }
    open my $h, '>:raw', $nome or die "$nome: $!"; print $h 'RIFF', pack('V', 36 + length $dados), 'WAVEfmt ', pack('VvvVVvv', 16, 1, 2, $R, $R * 4, 4, 16), 'data', pack('V', length $dados), $dados;
}

# Vento escuro que cresce, passa e deixa um grave no fim.
sub transicao {
    my ($f1, $f2) = (filtro(), filtro()); my ($fase, @s) = 0;
    for my $i (0 .. int(1.3 * $R) - 1) {
        my $t = $i / $R; my $x = ruido(); my $e = sino($t, .32, .14, .20);
        $fase += $PI2 * (42 + 60 * sino($t, .30, .2, .25)) / $R;
        push @s, 1.1 * $e * $f1->($x, 180 + 1500 * sino($t, .32, .16, .16), .5) + .5 * $e * $f2->($x, 90 + 420 * sino($t, .36, .2, .3), .35) + .55 * sino($t, .38, .12, .28) * sin $fase;
    }
    \@s
}

# Lâmina de energia: zumbido grave que sobe de tom ao passar, estala no acerto (0,40 s) e some.
sub espada {
    my $golpe = .40; my ($f1, $f2, $f3, $f4) = map { filtro() } 1 .. 4; my (@s, @fase); my ($raio, $brilho) = (0, 0);
    for my $i (0 .. int(1.6 * $R) - 1) {
        my $t = $i / $R; my $d = $t - $golpe; my $x = ruido();
        my $passa = sino($t, $golpe - .06, .13, .14); my $volta = .55 * sino($t, $golpe + .42, .2, .22);
        my $forca = ($t < .05 ? $t / .05 : 1) * ($t > .75 ? exp(-($t - .75) / .3) : 1);
        my $tom = 1 + .55 * $passa + .22 * $volta + ($d > 0 ? .5 * exp(-$d / .07) : 0) + .012 * sin($PI2 * 11 * $t);
        # Três serras quase iguais batem entre si: é o que dá vida ao zumbido.
        my $zumbe = 0; my @base = (86, 87.7, 172.9);
        for my $k (0 .. 2) { $fase[$k] += $base[$k] * $tom / $R; $fase[$k] -= int $fase[$k]; $zumbe += (.5, .5, .35)[$k] * (2 * $fase[$k] - 1) }
        $fase[3] += 43 * $tom / $R; my $grave = sin($PI2 * $fase[3]);
        # Tremor elétrico rápido por cima do zumbido.
        my $treme = 1 + .28 * sin($PI2 * 58 * $t) + .12 * sin($PI2 * 97 * $t);
        my $corpo = $f1->($zumbe, 260 + 900 * $passa + 420 * $volta, .55) + .5 * $f2->($zumbe, 950 + 2300 * $passa + 700 * $volta, .4);
        my $v = $forca * (.42 + 1.0 * $passa + .45 * $volta) * $treme * $corpo + .55 * $forca * (.5 + $passa) * $grave;
        $v += .35 * $forca * $passa * $f3->($x, 700 + 2600 * $passa, .6);
        # Faíscas: estalos curtos, muitos logo depois do acerto e raros no resto.
        my $chance = $d > 0 ? 170 * exp(-$d / .16) + 7 : 7; $raio = .5 + rand(.8) if rand() < $chance / $R; $raio *= .9965;
        $v += .8 * $forca * $raio * $f4->($x, 3300, .7);
        if ($d >= 0) {
            my $a = $d < .002 ? $d / .002 : 1;
            $brilho += (300 + 1500 * exp(-$d / .05)) / $R;
            $v += $a * (1.5 * exp(-$d / .09) * sin($PI2 * (52 * $d + 4 * (1 - exp(-$d / .03)))) + .8 * exp(-$d / .11) * sin($PI2 * $brilho + 2.5 * exp(-$d / .1) * sin($PI2 * 147 * $t)) + 1.0 * exp(-$d / .03) * $x);
        }
        push @s, $v / (1 + .35 * abs $v);
    }
    \@s
}

# O sabre em repouso: os mesmos elementos da espada, sem o golpe. Tudo cabe um número inteiro de vezes
# em 4 segundos e o filtro dá duas voltas antes de gravar, então a emenda não aparece.
sub descanso {
    my $n = 4 * $R; my ($f1, $f2, $f3) = map { filtro() } 1 .. 3; my (@estalo, @s); my ($raio, @fase) = 0;
    my @chispa = map { ruido() } 1 .. $n; $estalo[rand($n)] = .15 + rand(.3) for 1 .. 12;
    for my $i (0 .. 3 * $n - 1) {
        my $t = $i / $R; my $tom = 1 + .008 * sin($PI2 * .5 * $t); my $zumbe = 0; my @base = (86, 87.75, 173);
        for my $k (0 .. 2) { $fase[$k] += $base[$k] * $tom / $R; $fase[$k] -= int $fase[$k]; $zumbe += (.5, .5, .35)[$k] * (2 * $fase[$k] - 1) }
        $fase[3] += 43 * $tom / $R;
        my $treme = 1 + .2 * sin($PI2 * 58 * $t) + .08 * sin($PI2 * 97 * $t);
        $raio = $estalo[$i % $n] if $estalo[$i % $n]; $raio *= .9965;
        push @s, $treme * ($f1->($zumbe, 280, .55) + .4 * $f2->($zumbe, 900, .4)) + .3 * sin($PI2 * $fase[3]) + .35 * $raio * $f3->($chispa[$i % $n], 3000, .7);
    }
    \@s
}

my $t = transicao(); gravar('sons/transicao.wav', .85, sala($t, .16, .031, .047), sala($t, .16, .037, .053));
my $e = espada(); gravar('sons/espada.wav', .9, sala($e, .13, .029, .043), sala($e, .13, .034, .049));
my $n = 4 * $R; my $z = descanso(); my @lados = map { [@{$_}[2 * $n .. 3 * $n - 1]] } sala($z, .16, .031, .043), sala($z, .16, .037, .053); gravar('sons/descanso.wav', .6, @lados, 1);
