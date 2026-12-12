# Changelog

Todas as mudanças relevantes do ARA 342 são registradas aqui.

## 1.0.0 — 2026-12-12

- Primeira versão: agente de processos estocásticos em Erlang/OTP,
  zero dependências externas (só kernel/stdlib; sem rebar3, sem hex).
- Cadeias de Markov discretas: validação, distribuição após n passos,
  distribuição estacionária por sistema linear (funciona até em
  cadeias periódicas), iteração de potência, classificação de estados
  (absorvente/recorrente/transiente) e tempo médio de retorno.
- Matriz fundamental N = (I − Q)⁻¹ para cadeias absorventes, com
  probabilidades e tempos médios de absorção.
- Exemplos embutidos: clima de três estados (π = (21, 13, 12)/46),
  urna de Ehrenfest (estacionária binomial) e ruína do jogador
  (cadeia conferida com as fórmulas fechadas).
- Processo de Poisson e fila M/M/1 (ρ, P₀, L, Lq, W, Wq e simulação
  de eventos discretos), sempre com sementes fixas.
- Monte Carlo determinístico: frequência empírica do clima e ruína
  simulada em processos Erlang paralelos com sementes por trabalhador.
- CLI em pt-BR e servidor web próprio em 127.0.0.1:3420 com API JSON.
- 60 testes com harness próprio, gráfico SVG gerado à mão e conferido
  byte a byte, CI no GitHub Actions.
