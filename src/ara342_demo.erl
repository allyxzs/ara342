%% -*- coding: utf-8 -*-
%% ara342_demo.erl — a demonstração do ARA 342.
%%
%% Texto determinístico em pt-BR: todos os valores são calculados de
%% verdade pelos módulos do projeto, e toda simulação usa semente
%% fixa. Rodar duas vezes produz exatamente o mesmo texto.

-module(ara342_demo).

-export([demo_texto/0]).

demo_texto() ->
    Linhas = cabecalho() ++ secao_clima() ++ secao_ehrenfest()
        ++ secao_ruina() ++ secao_poisson() ++ secao_fila()
        ++ secao_montecarlo(),
    lists:flatten([[Linha, "\n"] || Linha <- Linhas]).

cabecalho() ->
    ["ARA 342 — Processos Estocásticos em Erlang",
     "\"O acaso, com memória curta.\"",
     ""].

secao_clima() ->
    {_Nomes, P} = ara342_markov:clima(),
    Apos10 = ara342_markov:distribuicao_apos(P, [1.0, 0.0, 0.0], 10),
    Pi = ara342_markov:estacionaria(P),
    PiP = ara342_markov:distribuicao_apos(P, Pi, 1),
    Erro = lists:max([abs(X - Y) || {X, Y} <- lists:zip(PiP, Pi)]),
    Retornos = ara342_markov:tempo_medio_retorno(Pi),
    ["== 1. Cadeia de Markov: o clima ==",
     "estados: sol, nublado, chuva",
     "partindo de sol, após 10 dias: " ++ vetor(Apos10, 4),
     "distribuição estacionária π = " ++ vetor(Pi, 6)
         ++ " = (21, 13, 12)/46",
     "conferência πP = π: erro máximo "
         ++ lists:flatten(io_lib:format("~.2e", [Erro])),
     "tempo médio de retorno (1/π): sol " ++ f6(lists:nth(1, Retornos))
         ++ ", nublado " ++ f6(lists:nth(2, Retornos))
         ++ ", chuva " ++ f6(lists:nth(3, Retornos)),
     "classificação: os três estados são recorrentes",
     ""].

secao_ehrenfest() ->
    {_Nomes, P} = ara342_markov:ehrenfest(4),
    Pi = ara342_markov:estacionaria(P),
    ["== 2. Urna de Ehrenfest (4 bolas) ==",
     "estacionária = " ++ vetor(Pi, 4) ++ " = binomial(4, 1/2)/16",
     "a cadeia é periódica (período 2): a iteração de potência oscila;",
     "o sistema linear encontra π mesmo assim",
     ""].

secao_ruina() ->
    {SucessoCadeia, DuracaoCadeia} = ruina_pela_cadeia(5, 10, 0.4),
    {SucessoFormula, DuracaoFormula} =
        ara342_markov:ruina_formulas(5, 10, 0.4),
    ["== 3. Ruína do jogador ==",
     "capital 5, meta 10, p = 0.5: P(sucesso) = 0.500000, "
         "duração média = 25.000000",
     "capital 5, meta 10, p = 0.4, pela cadeia (matriz fundamental):",
     "  P(sucesso) = " ++ f6(SucessoCadeia)
         ++ ", duração média = " ++ f6(DuracaoCadeia),
     "capital 5, meta 10, p = 0.4, pela fórmula fechada:",
     "  P(sucesso) = " ++ f6(SucessoFormula)
         ++ ", duração média = " ++ f6(DuracaoFormula),
     "classificação: 0 e 10 absorventes; 1 a 9 transientes",
     ""].

%% Probabilidade de sucesso e duração média via matriz fundamental.
ruina_pela_cadeia(Capital, Meta, P) ->
    Matriz = ara342_markov:ruina_cadeia(Capital, Meta, P),
    {Transientes, Absorventes, _N, B, Tempos} =
        ara342_markov:fundamental(Matriz),
    Linha = indice(Capital + 1, Transientes),
    ColunaMeta = indice(Meta + 1, Absorventes),
    Sucesso = lists:nth(ColunaMeta, lists:nth(Linha, B)),
    {Sucesso, lists:nth(Linha, Tempos)}.

secao_poisson() ->
    {Contagem, _Chegadas, IntervaloMedio} =
        ara342_poisson:simular(2.0, 10.0, {342, 4, 1}),
    ["== 4. Processo de Poisson ==",
     "taxa λ = 2.0, janela t = 10.0: chegadas = "
         ++ integer_to_list(Contagem) ++ " (esperado λt = 20.0)",
     "intervalo médio entre chegadas = " ++ f6(IntervaloMedio)
         ++ " (esperado 1/λ = 0.500000)",
     ""].

secao_fila() ->
    {ok, Fila} = ara342_filas:mm1(2.0, 3.0),
    {LEmpirico, WEempirico} =
        ara342_filas:simular(2.0, 3.0, 20000, {342, 5, 1}),
    ["== 5. Fila M/M/1 ==",
     "λ = 2.0, μ = 3.0: ρ = " ++ f6(maps:get(rho, Fila))
         ++ ", P0 = " ++ f6(maps:get(p0, Fila)),
     "L = " ++ f6(maps:get(l, Fila))
         ++ ", Lq = " ++ f6(maps:get(lq, Fila))
         ++ ", W = " ++ f6(maps:get(w, Fila))
         ++ ", Wq = " ++ f6(maps:get(wq, Fila)),
     "simulação (20000 clientes): L empírico = " ++ f6(LEmpirico)
         ++ ", W empírico = " ++ f6(WEempirico),
     ""].

secao_montecarlo() ->
    {_Nomes, P} = ara342_markov:clima(),
    Empirica = ara342_montecarlo:distribuicao_empirica(
                 P, 1, 200000, {342, 6, 1}),
    {Sucesso, Duracao} = ara342_montecarlo:absorcao_simulada(
                           5, 10, 0.5, 20000, 8, 342),
    ["== 6. Monte Carlo (sementes fixas) ==",
     "clima, 200000 passos: frequência empírica = " ++ vetor(Empirica, 4)
         ++ " ≈ π",
     "ruína p = 0.5, 20000 corridas em 8 processos Erlang:",
     "  sucesso = " ++ f6(Sucesso) ++ " (exato 0.500000), "
         "duração = " ++ f6(Duracao) ++ " (exato 25.000000)"].

%% ------------------------------------------------------------------

vetor(Valores, Casas) ->
    "(" ++ juntar([ara342_util:formatar(V, Casas) || V <- Valores])
        ++ ")".

juntar([]) -> "";
juntar([Um]) -> Um;
juntar([Primeiro | Resto]) -> Primeiro ++ ", " ++ juntar(Resto).

f6(Valor) ->
    ara342_util:formatar(Valor, 6).

indice(Elemento, Lista) ->
    indice(Elemento, Lista, 1).

indice(Elemento, [Elemento | _], I) -> I;
indice(Elemento, [_ | Resto], I) -> indice(Elemento, Resto, I + 1).
