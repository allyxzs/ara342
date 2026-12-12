<p align="center">
  <img src="assets/logo.svg" alt="ARA 342" width="180">
</p>

<h1 align="center">ARA 342 — Processos Estocásticos em Erlang</h1>

<p align="center"><em>"O acaso, com memória curta."</em></p>

<p align="center">
  <img alt="Erlang/OTP" src="https://img.shields.io/badge/Erlang%2FOTP-stdlib-A90533">
  <img alt="dependências" src="https://img.shields.io/badge/depend%C3%AAncias-zero-brightgreen">
  <img alt="testes" src="https://img.shields.io/badge/testes-60%2F60-brightgreen">
  <img alt="licença" src="https://img.shields.io/badge/licen%C3%A7a-MIT-blue">
</p>

Agente de **processos estocásticos** em Erlang/OTP, parte da família ARA de
agentes matemáticos de **allyxzs**. Cadeias de Markov, ruína do jogador,
urna de Ehrenfest, processo de Poisson, fila M/M/1 e Monte Carlo — tudo
calculado de verdade, com **zero dependências externas** (só kernel e
stdlib do OTP; sem rebar3, sem hex) e toda simulação com **semente fixa**,
para o resultado ser idêntico a cada execução.

<p align="center">
  <img src="assets/demo.gif" alt="Demonstração do ARA 342" width="820">
</p>

<p align="center">
  <img src="assets/print.png" alt="Saída do demo do ARA 342" width="820">
</p>

## O que ele faz

- **Cadeias de Markov discretas**: validação da matriz de transição,
  distribuição após *n* passos, distribuição estacionária π resolvendo o
  sistema linear πP = π (funciona até em cadeias **periódicas**, onde a
  iteração de potência oscila para sempre), iteração de potência,
  classificação de estados (absorvente, recorrente, transiente) e tempo
  médio de retorno 1/πᵢ.
- **Matriz fundamental** N = (I − Q)⁻¹ das cadeias absorventes, com
  probabilidades de absorção e tempos médios — inversão gaussiana à mão.
- **Exemplos embutidos**: o clima de três estados (sol, nublado, chuva),
  cuja estacionária exata é π = (21, 13, 12)/46; a **urna de Ehrenfest**
  com 4 bolas, cuja estacionária é a binomial (1, 4, 6, 4, 1)/16; e a
  **ruína do jogador**, conferida pela cadeia e pelas fórmulas fechadas.
- **Processo de Poisson**: chegadas simuladas com semente fixa, contagem
  na janela contra o esperado λt e intervalo médio contra 1/λ.
- **Fila M/M/1**: ρ = λ/μ, P₀ = 1 − ρ, L, Lq, W, Wq (lei de Little) e
  simulação de eventos discretos conferindo o L teórico. λ ≥ μ é
  rejeitado com erro claro: a fila explode e não tem estacionária.
- **Monte Carlo determinístico**: frequência empírica de uma trajetória
  longa do clima convergindo para π, e a ruína simulada em **processos
  Erlang paralelos** — cada trabalhador com semente própria, contagens
  inteiras somadas na ordem dos índices, resultado idêntico sempre.

<p align="center">
  <img src="assets/grafico.svg" alt="Distribuições estacionárias do clima e de Ehrenfest" width="760">
</p>

## Como rodar

Requer Erlang/OTP (qualquer versão recente; desenvolvido no OTP 27):

```sh
sudo apt install erlang-nox   # Debian/Ubuntu
./bin/ara342 demo
```

O lançador usa o `escript` do PATH (ou o apontado pela variável
`ESCRIPT`) e compila os módulos de `src/` em memória, sem deixar `.beam`
para trás. O `make build` compila para `build/` como verificação.

## Comandos

| Comando | O que faz |
| --- | --- |
| `./bin/ara342 --version` | mostra a versão (`ARA 342 1.0.0`) |
| `./bin/ara342 demo` | demonstração completa e determinística |
| `./bin/ara342 markov <exemplo> <passos>` | distribuição após *n* passos |
| `./bin/ara342 estacionaria <exemplo>` | distribuição estacionária π |
| `./bin/ara342 ruina <capital> <meta> <p>` | ruína do jogador |
| `./bin/ara342 fila <lambda> <mu>` | fila M/M/1 |
| `./bin/ara342 poisson <taxa> <tempo>` | processo de Poisson |
| `./bin/ara342 serve [--port 3420]` | servidor web em 127.0.0.1:3420 |

Exemplos de cadeia: `clima` e `ehrenfest`. Uso inválido imprime a ajuda
em pt-BR e sai com código 1.

```console
$ ./bin/ara342 ruina 5 10 0.4
Capital: 5
Meta: 10
p (probabilidade de ganhar 1): 0.400000
Probabilidade de sucesso: 0.116364
Duração média (passos): 19.181818
```

## Demonstração

```console
$ ./bin/ara342 demo
ARA 342 — Processos Estocásticos em Erlang
"O acaso, com memória curta."

== 1. Cadeia de Markov: o clima ==
estados: sol, nublado, chuva
partindo de sol, após 10 dias: (0.4568, 0.2825, 0.2607)
distribuição estacionária π = (0.456522, 0.282609, 0.260870) = (21, 13, 12)/46
conferência πP = π: erro máximo 5.6e-17
tempo médio de retorno (1/π): sol 2.190476, nublado 3.538462, chuva 3.833333
classificação: os três estados são recorrentes

== 2. Urna de Ehrenfest (4 bolas) ==
estacionária = (0.0625, 0.2500, 0.3750, 0.2500, 0.0625) = binomial(4, 1/2)/16
a cadeia é periódica (período 2): a iteração de potência oscila;
o sistema linear encontra π mesmo assim

== 3. Ruína do jogador ==
capital 5, meta 10, p = 0.5: P(sucesso) = 0.500000, duração média = 25.000000
capital 5, meta 10, p = 0.4, pela cadeia (matriz fundamental):
  P(sucesso) = 0.116364, duração média = 19.181818
capital 5, meta 10, p = 0.4, pela fórmula fechada:
  P(sucesso) = 0.116364, duração média = 19.181818
classificação: 0 e 10 absorventes; 1 a 9 transientes

== 4. Processo de Poisson ==
taxa λ = 2.0, janela t = 10.0: chegadas = 20 (esperado λt = 20.0)
intervalo médio entre chegadas = 0.470334 (esperado 1/λ = 0.500000)

== 5. Fila M/M/1 ==
λ = 2.0, μ = 3.0: ρ = 0.666667, P0 = 0.333333
L = 2.000000, Lq = 1.333333, W = 1.000000, Wq = 0.666667
simulação (20000 clientes): L empírico = 2.012953, W empírico = 0.998391

== 6. Monte Carlo (sementes fixas) ==
clima, 200000 passos: frequência empírica = (0.4549, 0.2828, 0.2623) ≈ π
ruína p = 0.5, 20000 corridas em 8 processos Erlang:
  sucesso = 0.500850 (exato 0.500000), duração = 24.929300 (exato 25.000000)
```

## Servidor web e API

```sh
./bin/ara342 serve          # http://127.0.0.1:3420/
```

O servidor é escrito à mão sobre `gen_tcp` e escuta **somente** em
127.0.0.1. Rotas:

| Rota | Resposta |
| --- | --- |
| `GET /` | página HTML em pt-BR |
| `GET /api/estacionaria?exemplo=clima` | estados e distribuição estacionária |
| `GET /api/ruina?capital=5&meta=10&p=0.5` | sucesso e duração média da ruína |
| `GET /api/fila?lambda=2&mu=3` | ρ, P₀, L, Lq, W, Wq da M/M/1 |
| `GET /api/poisson?taxa=2&tempo=10` | chegadas simuladas contra λt |
| `GET /api/grafico.svg` | gráfico das distribuições estacionárias |

Parâmetro ausente ou inválido → `400`; rota desconhecida → `404`;
método diferente de GET → `405`. JSON montado à mão, `charset=utf-8`
em todas as respostas.

```console
$ curl "http://127.0.0.1:3420/api/fila?lambda=2&mu=3"
{"lambda": 2.000000, "mu": 3.000000, "rho": 0.666667, "p0": 0.333333, "l": 2.000000, "lq": 1.333333, "w": 1.000000, "wq": 0.666667}
```

## A matemática

Uma **cadeia de Markov** é um processo sem memória longa: o próximo
estado depende só do atual, pelas probabilidades da matriz de transição
P. Se a cadeia é irredutível, existe uma única **distribuição
estacionária** π com πP = π — a fração do tempo que o processo passa em
cada estado no longo prazo. O tempo médio para voltar ao estado *i* é
1/πᵢ. No clima daqui, π = (21, 13, 12)/46: em 46 dias, uns 21 de sol,
13 nublados e 12 de chuva.

A **urna de Ehrenfest** (4 bolas trocando de urna ao acaso) é o modelo
clássico da irreversibilidade: a estacionária é a binomial
(1, 4, 6, 4, 1)/16, mas a cadeia é **periódica** de período 2 — a
paridade do número de bolas alterna a cada passo, e a iteração de
potência nunca assenta. Por isso π é calculado resolvendo o sistema
linear, não iterando.

Na **ruína do jogador**, estados 0 e meta são absorventes e os do meio,
transientes. A **matriz fundamental** N = (I − Q)⁻¹ conta as visitas
esperadas a cada estado transiente; dela saem a probabilidade de
sucesso e a duração média. Com capital 5, meta 10 e p = 0,5: sucesso
0,5 e duração 25. Com p = 0,4 (jogo desfavorável): sucesso ≈ 0,1164 e
duração ≈ 19,18 — a cadeia e a fórmula fechada
(1 − (q/p)ⁱ)/(1 − (q/p)ᴺ) conferem a 1e-9.

O **processo de Poisson** de taxa λ tem intervalos exponenciais de
média 1/λ e contagem média λt na janela. A **fila M/M/1** é o processo
de nascimento-morte mais simples: chegadas de Poisson, atendimento
exponencial, um servidor. Com λ = 2 e μ = 3, ρ = 2/3 do tempo o
servidor está ocupado, há L = 2 clientes em média no sistema e cada um
fica W = 1 unidade de tempo (lei de Little: L = λW).

## Testes

```sh
make test    # 60 testes, harness próprio, sai 0/1
make build   # compila os módulos para build/ com erlc
make demo
make serve
make clean
```

Os testes conferem os valores clássicos (π do clima e de Ehrenfest,
ruína pela cadeia contra a fórmula, M/M/1 contra os valores exatos),
a classificação de estados, a periodicidade de Ehrenfest, o
determinismo das simulações e que `assets/grafico.svg` é byte a byte o
que o gerador produz. O CI (GitHub Actions) instala o Erlang, roda
testes e build, e regenera o gráfico conferindo com `git diff`.

## Estrutura

```
ara342/
├── bin/ara342                  lançador (sh + escript)
├── src/
│   ├── main.escript            compila os módulos e chama a CLI
│   ├── ara342_markov.erl       cadeias, estacionária, fundamental
│   ├── ara342_poisson.erl      processo de Poisson
│   ├── ara342_filas.erl        fila M/M/1 e simulação
│   ├── ara342_montecarlo.erl   Monte Carlo (paralelo e determinístico)
│   ├── ara342_json.erl         JSON à mão
│   ├── ara342_svg.erl          gráfico gerado à mão
│   ├── ara342_demo.erl         a demonstração
│   ├── ara342_web.erl          servidor HTTP em gen_tcp
│   ├── ara342_cli.erl          interface de linha de comando
│   └── ara342_util.erl         formatação e leitura de números
├── tests/test_ara342.escript   60 testes
├── tools/
│   ├── gerar_svg.escript       regenera assets/grafico.svg
│   └── make_gifs.py            gera demo.gif e print.png (PIL)
├── assets/                     logo, gráfico, GIF e print
├── Makefile
└── .github/workflows/ci.yml
```

## Licença

MIT — veja [LICENSE](LICENSE). Feito por **allyxzs**.
