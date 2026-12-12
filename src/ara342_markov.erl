%% -*- coding: utf-8 -*-
%% ara342_markov.erl — cadeias de Markov discretas de estados finitos.
%%
%% Uma cadeia é uma matriz de transição P (lista de listas de floats):
%% P[i][j] é a probabilidade de ir do estado i para o estado j num passo.
%% Cada linha soma 1. Aqui moram:
%%
%%   * validação da matriz e distribuição após n passos;
%%   * distribuição estacionária π (πP = π), resolvendo o sistema linear
%%     — funciona até para cadeias periódicas, como a urna de Ehrenfest,
%%     onde a iteração de potência oscila para sempre;
%%   * iteração de potência (para cadeias aperiódicas, como o clima);
%%   * classificação de estados: absorvente, recorrente, transiente;
%%   * matriz fundamental N = (I - Q)^-1 das cadeias absorventes, com
%%     probabilidades e tempos médios de absorção;
%%   * os exemplos embutidos: clima, urna de Ehrenfest e ruína do jogador
%%     (cadeia e fórmulas fechadas, para conferir uma com a outra).

-module(ara342_markov).

-export([validar/1,
         distribuicao_apos/3,
         estacionaria/1,
         iteracao_potencia/2,
         classificacao/1,
         alcancaveis/2,
         fundamental/1,
         tempo_medio_retorno/1,
         clima/0,
         ehrenfest/1,
         ruina_cadeia/3,
         ruina_formulas/3,
         exemplo/1,
         nomes_exemplos/0]).

%% ------------------------------------------------------------------
%% Validação e evolução da distribuição
%% ------------------------------------------------------------------

%% ok se P é quadrada, entradas em [0,1] e linhas somando 1.
validar(P) ->
    N = length(P),
    Quadrada = lists:all(fun(Linha) -> length(Linha) =:= N end, P),
    Entradas = lists:all(
                 fun(Linha) ->
                         lists:all(fun(X) -> X >= 0.0 andalso X =< 1.0 end,
                                   Linha)
                 end, P),
    Somas = lists:all(fun(Linha) -> abs(lists:sum(Linha) - 1.0) < 1.0e-9 end,
                      P),
    if
        not Quadrada -> {error, matriz_nao_quadrada};
        not Entradas -> {error, probabilidade_fora_do_intervalo};
        not Somas -> {error, linhas_nao_somam_um};
        true -> ok
    end.

%% v' = vP (vetor linha vezes matriz).
vetor_vezes_matriz(V, P) ->
    Colunas = transpor(P),
    [produto_escalar(V, Coluna) || Coluna <- Colunas].

produto_escalar(A, B) ->
    lists:sum([X * Y || {X, Y} <- lists:zip(A, B)]).

transpor([[] | _]) -> [];
transpor(P) ->
    [[hd(Linha) || Linha <- P] | transpor([tl(Linha) || Linha <- P])].

%% Distribuição após Passos passos partindo de V0.
distribuicao_apos(_P, V0, 0) ->
    V0;
distribuicao_apos(P, V0, Passos) when Passos > 0 ->
    distribuicao_apos(P, vetor_vezes_matriz(V0, P), Passos - 1).

%% ------------------------------------------------------------------
%% Distribuição estacionária
%% ------------------------------------------------------------------

%% Resolve π(P - I) = 0 com Σπ = 1 por eliminação gaussiana.
%% A última equação do sistema homogêneo é trocada pela soma = 1.
estacionaria(P) ->
    N = length(P),
    %% Sistema A π = b com A = (P - I)^T, última linha virando uns.
    A0 = [[elemento(P, J, I) - delta(I, J) || J <- seq(N)] || I <- seq(N)],
    A = lists:sublist(A0, N - 1) ++ [lists:duplicate(N, 1.0)],
    B = lists:duplicate(N - 1, 0.0) ++ [1.0],
    resolver_sistema(A, B).

%% Iteração de potência: v, vP, vP², ... até estabilizar.
%% Em cadeias periódicas não converge (oscila) — devolve erro após o
%% limite de iterações, em vez de fingir um resultado.
iteracao_potencia(P, V0) ->
    iteracao_potencia(P, V0, 1.0e-12, 100000, 0).

iteracao_potencia(_P, _V, _Tol, Maximo, Iteracoes)
  when Iteracoes >= Maximo ->
    {error, nao_convergiu};
iteracao_potencia(P, V, Tol, Maximo, Iteracoes) ->
    V1 = vetor_vezes_matriz(V, P),
    Diferenca = lists:max([abs(X - Y) || {X, Y} <- lists:zip(V1, V)]),
    case Diferenca < Tol of
        true -> {ok, V1, Iteracoes + 1};
        false -> iteracao_potencia(P, V1, Tol, Maximo, Iteracoes + 1)
    end.

%% Tempo médio de retorno ao estado i é 1/πi (teorema de Kac).
tempo_medio_retorno(Pi) ->
    [case X > 0.0 of
         true -> 1.0 / X;
         false -> infinito
     end || X <- Pi].

%% ------------------------------------------------------------------
%% Classificação de estados
%% ------------------------------------------------------------------

%% Estados alcançáveis a partir de I (incluindo o próprio I), por busca
%% no grafo de suporte (arestas onde P[i][j] > 0).
alcancaveis(P, I) ->
    alcancaveis(P, [I], []).

alcancaveis(_P, [], Visitados) ->
    lists:sort(Visitados);
alcancaveis(P, [Atual | Fila], Visitados) ->
    case lists:member(Atual, Visitados) of
        true ->
            alcancaveis(P, Fila, Visitados);
        false ->
            Vizinhos = [J || J <- seq(length(P)),
                             elemento(P, Atual, J) > 0.0],
            alcancaveis(P, Fila ++ Vizinhos, [Atual | Visitados])
    end.

%% [{Estado, absorvente | recorrente | transiente}].
%% Recorrente: todo estado alcançável a partir dele consegue voltar
%% (classe fechada). Absorvente é o caso particular P[i][i] = 1.
classificacao(P) ->
    [{I, classificar_estado(P, I)} || I <- seq(length(P))].

classificar_estado(P, I) ->
    case elemento(P, I, I) == 1.0 of
        true ->
            absorvente;
        false ->
            Alcancaveis = alcancaveis(P, I),
            Fechada = lists:all(
                        fun(J) -> lists:member(I, alcancaveis(P, J)) end,
                        Alcancaveis),
            case Fechada of
                true -> recorrente;
                false -> transiente
            end
    end.

%% ------------------------------------------------------------------
%% Matriz fundamental (cadeias absorventes)
%% ------------------------------------------------------------------

%% Separa transientes (T) e absorventes (A) e calcula:
%%   N = (I - Q)^-1   visitas esperadas a cada estado transiente
%%   B = N R          probabilidade de absorção em cada absorvente
%%   tempos = N 1     tempo médio até a absorção
%% Devolve {Transientes, Absorventes, N, B, Tempos}.
fundamental(P) ->
    Classes = classificacao(P),
    Transientes = [I || {I, transiente} <- Classes],
    Absorventes = [I || {I, absorvente} <- Classes],
    Q = [[elemento(P, I, J) || J <- Transientes] || I <- Transientes],
    R = [[elemento(P, I, J) || J <- Absorventes] || I <- Transientes],
    M = length(Transientes),
    ImenosQ = [[delta(I, J) - elemento(Q, I, J) || J <- seq(M)]
               || I <- seq(M)],
    N = inverter(ImenosQ),
    B = multiplicar_matrizes(N, R),
    Tempos = [lists:sum(Linha) || Linha <- N],
    {Transientes, Absorventes, N, B, Tempos}.

multiplicar_matrizes(A, B) ->
    Colunas = transpor(B),
    [[produto_escalar(Linha, Coluna) || Coluna <- Colunas] || Linha <- A].

%% ------------------------------------------------------------------
%% Álgebra linear à mão (eliminação gaussiana com pivô parcial)
%% ------------------------------------------------------------------

resolver_sistema(A, B) ->
    N = length(A),
    Aumentada = [Linha ++ [lists:nth(I, B)]
                 || {I, Linha} <- enumerar(A)],
    Triangular = eliminar(Aumentada, 1, N),
    substituicao_reversa(Triangular, N).

inverter(A) ->
    N = length(A),
    Aumentada = [Linha ++ [delta(I, J) || J <- seq(N)]
                 || {I, Linha} <- enumerar(A)],
    Triangular = eliminar(Aumentada, 1, N),
    Colunas = [[lists:nth(N + J, Linha) || Linha <- Triangular]
               || J <- seq(N)],
    %% Cada coluna da inversa é a solução com o lado direito da coluna.
    Solucoes = [substituicao_reversa(
                  [lists:sublist(Linha, N) ++ [lists:nth(I, Coluna)]
                   || {I, Linha} <- enumerar(Triangular)], N)
                || Coluna <- Colunas],
    transpor(Solucoes).

%% Zera abaixo da diagonal, coluna a coluna, com pivô parcial.
eliminar(Linhas, Coluna, N) when Coluna > N ->
    Linhas;
eliminar(Linhas, Coluna, N) ->
    %% Troca a linha atual pela de maior pivô absoluto na coluna.
    Candidatas = lists:sublist(Linhas, Coluna, N - Coluna + 1),
    {_, Deslocamento} =
        lists:foldl(
          fun({K, Linha}, {Melhor, MelhorK}) ->
                  Valor = abs(lists:nth(Coluna, Linha)),
                  case Valor > Melhor of
                      true -> {Valor, K};
                      false -> {Melhor, MelhorK}
                  end
          end, {-1.0, 0}, enumerar(Candidatas)),
    Linhas1 = trocar(Linhas, Coluna, Coluna + Deslocamento - 1),
    Pivo = lists:nth(Coluna, lists:nth(Coluna, Linhas1)),
    Linhas2 = [case I =< Coluna of
                   true ->
                       Linha;
                   false ->
                       Fator = lists:nth(Coluna, Linha) / Pivo,
                       [X - Fator * Y
                        || {X, Y} <- lists:zip(
                                       Linha, lists:nth(Coluna, Linhas1))]
               end || {I, Linha} <- enumerar(Linhas1)],
    eliminar(Linhas2, Coluna + 1, N).

substituicao_reversa(Linhas, N) ->
    substituicao_reversa(Linhas, N, []).

substituicao_reversa(_Linhas, 0, Solucao) ->
    Solucao;
substituicao_reversa(Linhas, I, Conhecidos) ->
    Linha = lists:nth(I, Linhas),
    N = length(Linha) - 1,
    Soma = lists:sum([lists:nth(J, Linha) * X
                      || {J, X} <- lists:zip(lists:seq(I + 1, N),
                                             Conhecidos)]),
    Xi = (lists:last(Linha) - Soma) / lists:nth(I, Linha),
    substituicao_reversa(Linhas, I - 1, [Xi | Conhecidos]).

trocar(Lista, I, I) ->
    Lista;
trocar(Lista, I, J) ->
    A = lists:nth(I, Lista),
    B = lists:nth(J, Lista),
    [case K of
         I -> B;
         J -> A;
         _ -> X
     end || {K, X} <- enumerar(Lista)].

%% ------------------------------------------------------------------
%% Exemplos embutidos
%% ------------------------------------------------------------------

%% Clima de três estados; estacionária exata (21, 13, 12)/46.
clima() ->
    {["sol", "nublado", "chuva"],
     [[0.7, 0.2, 0.1],
      [0.3, 0.4, 0.3],
      [0.2, 0.3, 0.5]]}.

%% Urna de Ehrenfest com N bolas: o estado é quantas estão na urna A.
%% A cada passo uma bola sorteada troca de urna. A estacionária é a
%% binomial(N, 1/2)/2^N — e a cadeia é periódica de período 2.
ehrenfest(N) ->
    Nomes = [integer_to_list(I) || I <- lists:seq(0, N)],
    P = [[probabilidade_ehrenfest(N, I, J) || J <- lists:seq(0, N)]
         || I <- lists:seq(0, N)],
    {Nomes, P}.

probabilidade_ehrenfest(N, I, J) when J =:= I - 1 -> I / N;
probabilidade_ehrenfest(N, I, J) when J =:= I + 1 -> (N - I) / N;
probabilidade_ehrenfest(_N, _I, _J) -> 0.0.

%% Ruína do jogador como cadeia: estados 0..Meta (capital), absorventes
%% nas pontas; a cada passo ganha 1 com probabilidade P, perde com 1-P.
ruina_cadeia(_Capital, Meta, P) ->
    [[probabilidade_ruina(Meta, P, I, J) || J <- lists:seq(0, Meta)]
     || I <- lists:seq(0, Meta)].

probabilidade_ruina(_Meta, _P, 0, 0) -> 1.0;
probabilidade_ruina(Meta, _P, Meta, Meta) -> 1.0;
probabilidade_ruina(Meta, P, I, J) when I > 0, I < Meta, J =:= I + 1 -> P;
probabilidade_ruina(Meta, P, I, J) when I > 0, I < Meta, J =:= I - 1 -> 1.0 - P;
probabilidade_ruina(_Meta, _P, _I, _J) -> 0.0.

%% Fórmulas fechadas da ruína: {ProbabilidadeDeSucesso, DuracaoMedia}.
ruina_formulas(Capital, Meta, P) when P == 0.5 ->
    {Capital / Meta, float(Capital * (Meta - Capital))};
ruina_formulas(Capital, Meta, P) ->
    Q = 1.0 - P,
    Razao = Q / P,
    Sucesso = (1.0 - math:pow(Razao, Capital))
        / (1.0 - math:pow(Razao, Meta)),
    Duracao = Capital / (Q - P) - Meta / (Q - P) * Sucesso,
    {Sucesso, Duracao}.

nomes_exemplos() ->
    ["clima", "ehrenfest"].

%% {Nomes, Matriz, EstadoInicial} ou erro.
exemplo("clima") ->
    {Nomes, P} = clima(),
    {ok, Nomes, P, 1};
exemplo("ehrenfest") ->
    {Nomes, P} = ehrenfest(4),
    {ok, Nomes, P, 3};
exemplo(_Outro) ->
    {error, exemplo_desconhecido}.

%% ------------------------------------------------------------------
%% Miudezas
%% ------------------------------------------------------------------

seq(N) -> lists:seq(1, N).

enumerar(Lista) -> lists:zip(lists:seq(1, length(Lista)), Lista).

elemento(Matriz, I, J) -> lists:nth(J, lists:nth(I, Matriz)).

delta(I, I) -> 1.0;
delta(_I, _J) -> 0.0.
