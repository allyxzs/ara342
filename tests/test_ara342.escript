#!/usr/bin/env escript
%% -*- coding: utf-8 -*-
%% test_ara342.escript — testes do ARA 342, harness próprio.
%%
%% Rode com `make test` ou `escript tests/test_ara342.escript`.
%% Sai com código 0 se tudo passar, 1 se algo falhar.

main(_) ->
    io:setopts([{encoding, unicode}]),
    Raiz = filename:dirname(filename:dirname(escript:script_name())),
    Modulos = ["ara342_util", "ara342_markov", "ara342_poisson",
               "ara342_filas", "ara342_montecarlo", "ara342_json",
               "ara342_svg", "ara342_demo", "ara342_web",
               "ara342_cli"],
    [carregar(Raiz, Modulo) || Modulo <- Modulos],
    put(total, 0),
    put(falhas, 0),
    testes_markov(),
    testes_ruina(),
    testes_poisson(),
    testes_filas(),
    testes_montecarlo(),
    testes_json_svg_demo(Raiz),
    Total = get(total),
    Falhas = get(falhas),
    io:format("~n~p/~p testes passaram~n", [Total - Falhas, Total]),
    case Falhas of
        0 -> erlang:halt(0, [{flush, true}]);
        _ ->
            io:format("~p falha(s)!~n", [Falhas]),
            erlang:halt(1, [{flush, true}])
    end.

carregar(Raiz, Modulo) ->
    Caminho = filename:join([Raiz, "src", Modulo ++ ".erl"]),
    {ok, Nome, Binario} = compile:file(Caminho, [binary, report_errors]),
    {module, Nome} = code:load_binary(Nome, Caminho, Binario),
    ok.

%% ------------------------------------------------------------------
%% Harness
%% ------------------------------------------------------------------

verifica(Descricao, Condicao) ->
    put(total, get(total) + 1),
    case Condicao of
        true -> ok;
        false ->
            put(falhas, get(falhas) + 1),
            io:format("FALHOU: ~ts~n", [Descricao])
    end.

perto(Descricao, Esperado, Obtido, Tolerancia) ->
    verifica(Descricao ++ " (esperado " ++ numero(Esperado)
             ++ ", obtido " ++ numero(Obtido) ++ ")",
             abs(Esperado - Obtido) =< Tolerancia).

vetor_perto(Descricao, Esperado, Obtido, Tolerancia) ->
    verifica(Descricao,
             length(Esperado) =:= length(Obtido)
             andalso lists:all(
                       fun({E, O}) -> abs(E - O) =< Tolerancia end,
                       lists:zip(Esperado, Obtido))).

numero(Valor) ->
    ara342_util:formatar(Valor, 6).

%% ------------------------------------------------------------------
%% Cadeias de Markov
%% ------------------------------------------------------------------

testes_markov() ->
    {_Nomes, Clima} = ara342_markov:clima(),
    verifica("matriz do clima é válida",
             ara342_markov:validar(Clima) =:= ok),
    verifica("linha que não soma 1 é rejeitada",
             ara342_markov:validar([[0.5, 0.4], [0.1, 0.9]])
             =:= {error, linhas_nao_somam_um}),
    verifica("matriz não quadrada é rejeitada",
             ara342_markov:validar([[1.0, 0.0]])
             =:= {error, matriz_nao_quadrada}),
    vetor_perto("clima após 1 dia partindo de sol",
                [0.7, 0.2, 0.1],
                ara342_markov:distribuicao_apos(Clima, [1.0, 0.0, 0.0], 1),
                1.0e-12),
    vetor_perto("clima após 0 dias é a distribuição inicial",
                [1.0, 0.0, 0.0],
                ara342_markov:distribuicao_apos(Clima, [1.0, 0.0, 0.0], 0),
                1.0e-12),
    Pi = ara342_markov:estacionaria(Clima),
    vetor_perto("estacionária do clima é (21, 13, 12)/46",
                [21/46, 13/46, 12/46], Pi, 1.0e-12),
    perto("estacionária do clima soma 1", 1.0, lists:sum(Pi), 1.0e-12),
    vetor_perto("conferência πP = π no clima",
                Pi, ara342_markov:distribuicao_apos(Clima, Pi, 1),
                1.0e-12),
    {ok, PiPotencia, _Iteracoes} =
        ara342_markov:iteracao_potencia(Clima, [1.0, 0.0, 0.0]),
    vetor_perto("iteração de potência chega na mesma π",
                Pi, PiPotencia, 1.0e-9),
    vetor_perto("tempo médio de retorno é 1/π",
                [46/21, 46/13, 46/12],
                ara342_markov:tempo_medio_retorno(Pi), 1.0e-9),
    verifica("clima: os três estados são recorrentes",
             ara342_markov:classificacao(Clima)
             =:= [{1, recorrente}, {2, recorrente}, {3, recorrente}]),
    verifica("clima: de sol alcança todos os estados",
             ara342_markov:alcancaveis(Clima, 1) =:= [1, 2, 3]),
    %% Ehrenfest
    {_NomesE, Ehrenfest} = ara342_markov:ehrenfest(4),
    verifica("matriz de Ehrenfest é válida",
             ara342_markov:validar(Ehrenfest) =:= ok),
    PiE = ara342_markov:estacionaria(Ehrenfest),
    vetor_perto("estacionária de Ehrenfest é binomial(4, 1/2)/16",
                [1/16, 4/16, 6/16, 4/16, 1/16], PiE, 1.0e-12),
    vetor_perto("conferência πP = π em Ehrenfest",
                PiE, ara342_markov:distribuicao_apos(Ehrenfest, PiE, 1),
                1.0e-12),
    verifica("Ehrenfest: todos os estados são recorrentes",
             lists:all(fun({_I, Classe}) -> Classe =:= recorrente end,
                       ara342_markov:classificacao(Ehrenfest))),
    %% Periódica: a iteração de potência oscila e não converge.
    verifica("Ehrenfest é periódica: potência não converge",
             ara342_markov:iteracao_potencia(Ehrenfest,
                                             [1.0, 0.0, 0.0, 0.0, 0.0])
             =:= {error, nao_convergiu}),
    verifica("exemplo desconhecido devolve erro",
             ara342_markov:exemplo("xadrez")
             =:= {error, exemplo_desconhecido}).

%% ------------------------------------------------------------------
%% Ruína do jogador
%% ------------------------------------------------------------------

testes_ruina() ->
    %% p = 0,5: valores clássicos.
    {Sucesso50, Duracao50} = ara342_markov:ruina_formulas(5, 10, 0.5),
    perto("ruína p=0,5: P(sucesso) = 0,5", 0.5, Sucesso50, 1.0e-12),
    perto("ruína p=0,5: duração média = 25", 25.0, Duracao50, 1.0e-12),
    %% p = 0,4: cadeia (matriz fundamental) contra fórmula fechada.
    {SucessoFormula, DuracaoFormula} =
        ara342_markov:ruina_formulas(5, 10, 0.4),
    perto("ruína p=0,4: P(sucesso) ≈ 0,116364",
          0.116364, SucessoFormula, 1.0e-6),
    Matriz = ara342_markov:ruina_cadeia(5, 10, 0.4),
    verifica("matriz da ruína é válida",
             ara342_markov:validar(Matriz) =:= ok),
    {Transientes, Absorventes, _N, B, Tempos} =
        ara342_markov:fundamental(Matriz),
    verifica("ruína: transientes são 1..9 (índices 2..10)",
             Transientes =:= lists:seq(2, 10)),
    verifica("ruína: absorventes são 0 e 10 (índices 1 e 11)",
             Absorventes =:= [1, 11]),
    %% Capital 5 é o índice 6 da cadeia, 5º transiente.
    LinhaB = lists:nth(5, B),
    perto("cadeia vs fórmula: P(sucesso) p=0,4",
          SucessoFormula, lists:nth(2, LinhaB), 1.0e-9),
    perto("probabilidades de absorção somam 1",
          1.0, lists:sum(LinhaB), 1.0e-12),
    perto("cadeia vs fórmula: duração média p=0,4",
          DuracaoFormula, lists:nth(5, Tempos), 1.0e-9),
    %% E também em p = 0,5 pela cadeia.
    Matriz50 = ara342_markov:ruina_cadeia(5, 10, 0.5),
    {_T, _A, _N50, B50, Tempos50} = ara342_markov:fundamental(Matriz50),
    perto("cadeia p=0,5: P(sucesso) = 0,5",
          0.5, lists:nth(2, lists:nth(5, B50)), 1.0e-12),
    perto("cadeia p=0,5: duração média = 25",
          25.0, lists:nth(5, Tempos50), 1.0e-9),
    Classes = ara342_markov:classificacao(Matriz),
    verifica("ruína: 0 e 10 absorventes, meio transiente",
             lists:nth(1, Classes) =:= {1, absorvente}
             andalso lists:nth(11, Classes) =:= {11, absorvente}
             andalso lists:nth(6, Classes) =:= {6, transiente}).

%% ------------------------------------------------------------------
%% Processo de Poisson
%% ------------------------------------------------------------------

testes_poisson() ->
    {Contagem, Chegadas, IntervaloMedio} =
        ara342_poisson:simular(2.0, 10.0, {342, 4, 1}),
    verifica("Poisson λ=2, t=10: contagem perto de λt=20",
             abs(Contagem - 20) =< 12),
    verifica("Poisson: chegadas dentro da janela e ordenadas",
             Chegadas =:= lists:sort(Chegadas)
             andalso lists:all(fun(T) -> T > 0.0 andalso T =< 10.0 end,
                               Chegadas)),
    verifica("Poisson: intervalo médio perto de 1/λ=0,5",
             abs(IntervaloMedio - 0.5) < 0.25),
    {Contagem2, _, _} = ara342_poisson:simular(2.0, 10.0, {342, 4, 1}),
    verifica("Poisson com semente fixa é determinístico",
             Contagem =:= Contagem2).

%% ------------------------------------------------------------------
%% Fila M/M/1
%% ------------------------------------------------------------------

testes_filas() ->
    {ok, Fila} = ara342_filas:mm1(2.0, 3.0),
    perto("M/M/1 λ=2, μ=3: ρ = 2/3", 2/3, maps:get(rho, Fila), 1.0e-12),
    perto("M/M/1: P0 = 1/3", 1/3, maps:get(p0, Fila), 1.0e-12),
    perto("M/M/1: L = 2", 2.0, maps:get(l, Fila), 1.0e-12),
    perto("M/M/1: Lq = 4/3", 4/3, maps:get(lq, Fila), 1.0e-12),
    perto("M/M/1: W = 1", 1.0, maps:get(w, Fila), 1.0e-12),
    perto("M/M/1: Wq = 2/3", 2/3, maps:get(wq, Fila), 1.0e-12),
    perto("M/M/1: lei de Little L = λW",
          maps:get(l, Fila), 2.0 * maps:get(w, Fila), 1.0e-12),
    perto("M/M/1: P2 = (1-ρ)ρ² = 4/27",
          4/27, ara342_filas:probabilidade_n(2.0, 3.0, 2), 1.0e-12),
    SomaPn = lists:sum([ara342_filas:probabilidade_n(2.0, 3.0, N)
                        || N <- lists:seq(0, 200)]),
    perto("M/M/1: Σ Pn = 1", 1.0, SomaPn, 1.0e-9),
    verifica("M/M/1 com λ >= μ é instável",
             ara342_filas:mm1(3.0, 3.0) =:= {error, fila_instavel}
             andalso ara342_filas:mm1(4.0, 3.0)
                     =:= {error, fila_instavel}),
    verifica("M/M/1 com taxa não positiva é erro",
             ara342_filas:mm1(0.0, 3.0)
             =:= {error, taxas_devem_ser_positivas}),
    {LEmpirico, WEempirico} =
        ara342_filas:simular(2.0, 3.0, 20000, {342, 5, 1}),
    verifica("simulação M/M/1: L empírico perto de 2",
             abs(LEmpirico - 2.0) < 0.35),
    verifica("simulação M/M/1: W empírico perto de 1",
             abs(WEempirico - 1.0) < 0.2).

%% ------------------------------------------------------------------
%% Monte Carlo
%% ------------------------------------------------------------------

testes_montecarlo() ->
    {_Nomes, Clima} = ara342_markov:clima(),
    Empirica = ara342_montecarlo:distribuicao_empirica(
                 Clima, 1, 200000, {342, 6, 1}),
    vetor_perto("Monte Carlo do clima converge para π",
                [21/46, 13/46, 12/46], Empirica, 0.01),
    {Sucesso, Duracao} = ara342_montecarlo:absorcao_simulada(
                           5, 10, 0.5, 20000, 8, 342),
    verifica("Monte Carlo da ruína: sucesso perto de 0,5",
             abs(Sucesso - 0.5) < 0.02),
    verifica("Monte Carlo da ruína: duração perto de 25",
             abs(Duracao - 25.0) < 1.0),
    {Sucesso2, Duracao2} = ara342_montecarlo:absorcao_simulada(
                             5, 10, 0.5, 20000, 8, 342),
    verifica("Monte Carlo paralelo é determinístico",
             Sucesso =:= Sucesso2 andalso Duracao =:= Duracao2).

%% ------------------------------------------------------------------
%% JSON, SVG e demo
%% ------------------------------------------------------------------

testes_json_svg_demo(Raiz) ->
    verifica("JSON escapa aspas",
             ara342_json:texto("a\"b") =:= "\"a\\\"b\""),
    verifica("JSON objeto",
             ara342_json:objeto([{"aceita", ara342_json:booleano(true)}])
             =:= "{\"aceita\": true}"),
    verifica("JSON lista de números",
             ara342_json:lista_numeros([1, 0.5])
             =:= "[1, 0.500000]"),
    Svg = ara342_svg:gerar_grafico_svg(),
    verifica("grafico.svg começa com <svg",
             lists:prefix("<svg", Svg)),
    verifica("grafico.svg termina com quebra de linha",
             lists:last(Svg) =:= $\n),
    {ok, Arquivo} = file:read_file(
                      filename:join([Raiz, "assets", "grafico.svg"])),
    verifica("assets/grafico.svg é byte a byte o gerador",
             Arquivo =:= unicode:characters_to_binary(Svg)),
    Demo = ara342_demo:demo_texto(),
    verifica("demo menciona o ARA 342",
             string:find(Demo, "ARA 342") =/= nomatch),
    verifica("demo mostra a estacionária do clima",
             string:find(Demo, "(21, 13, 12)/46") =/= nomatch),
    verifica("demo é determinístico",
             Demo =:= ara342_demo:demo_texto()).
