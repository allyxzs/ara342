%% -*- coding: utf-8 -*-
%% ara342_montecarlo.erl — simulações de Monte Carlo determinísticas.
%%
%% Toda simulação recebe semente fixa: o resultado é idêntico a cada
%% execução. A ruína do jogador roda em processos Erlang paralelos —
%% o toque de concorrência da linguagem — sem perder o determinismo:
%% cada trabalhador tem semente própria derivada da base, devolve
%% contagens inteiras (sucessos e soma das durações) e o pai soma na
%% ordem dos índices. Inteiros somam igual em qualquer ordem de
%% chegada das mensagens; o resultado impresso nunca muda.

-module(ara342_montecarlo).

-export([distribuicao_empirica/4, absorcao_simulada/6]).

%% Frequência empírica dos estados numa trajetória longa da cadeia.
distribuicao_empirica(P, Inicial, Passos, Semente) ->
    rand:seed(exsss, Semente),
    N = length(P),
    Contagens = trajetoria(P, Inicial, Passos,
                           lists:duplicate(N, 0)),
    [C / Passos || C <- Contagens].

trajetoria(_P, _Atual, 0, Contagens) ->
    Contagens;
trajetoria(P, Atual, Restam, Contagens) ->
    Contagens1 = incrementar(Contagens, Atual),
    Proximo = sortear(lists:nth(Atual, P)),
    trajetoria(P, Proximo, Restam - 1, Contagens1).

incrementar(Lista, Indice) ->
    [case I =:= Indice of
         true -> X + 1;
         false -> X
     end || {I, X} <- lists:zip(lists:seq(1, length(Lista)), Lista)].

%% Sorteia o próximo estado pela linha de transição.
sortear(Linha) ->
    sortear(Linha, rand:uniform(), 1).

sortear([_Ultima], _U, Indice) ->
    Indice;
sortear([Probabilidade | Resto], U, Indice) ->
    case U =< Probabilidade of
        true -> Indice;
        false -> sortear(Resto, U - Probabilidade, Indice + 1)
    end.

%% Ruína do jogador simulada em paralelo.
%% Devolve {FrequenciaDeSucesso, DuracaoMedia}.
absorcao_simulada(Capital, Meta, P, Corridas, Trabalhadores, Semente) ->
    Pai = self(),
    PorTrabalhador = distribuir(Corridas, Trabalhadores),
    [spawn(fun() ->
                   rand:seed(exsss, {Semente, Indice, 342}),
                   Resultado = correr(Capital, Meta, P, Quantidade,
                                      {0, 0}),
                   Pai ! {resultado, Indice, Resultado}
           end)
     || {Indice, Quantidade} <- lists:zip(
                                   lists:seq(1, Trabalhadores),
                                   PorTrabalhador)],
    Resultados = [receive {resultado, Indice, Resultado} -> Resultado end
                  || Indice <- lists:seq(1, Trabalhadores)],
    Sucessos = lists:sum([S || {S, _} <- Resultados]),
    Duracoes = lists:sum([D || {_, D} <- Resultados]),
    {Sucessos / Corridas, Duracoes / Corridas}.

%% Divide as corridas entre os trabalhadores (o resto vai para os
%% primeiros) — divisão fixa, parte do determinismo.
distribuir(Total, Partes) ->
    Base = Total div Partes,
    Resto = Total rem Partes,
    [Base + (case I =< Resto of true -> 1; false -> 0 end)
     || I <- lists:seq(1, Partes)].

correr(_Capital, _Meta, _P, 0, Acumulado) ->
    Acumulado;
correr(Capital, Meta, P, Restam, {Sucessos, Duracoes}) ->
    {Sucesso, Duracao} = uma_corrida(Capital, Meta, P, 0),
    correr(Capital, Meta, P, Restam - 1,
           {Sucessos + Sucesso, Duracoes + Duracao}).

uma_corrida(0, _Meta, _P, Passos) ->
    {0, Passos};
uma_corrida(Meta, Meta, _P, Passos) ->
    {1, Passos};
uma_corrida(Capital, Meta, P, Passos) ->
    case rand:uniform() =< P of
        true -> uma_corrida(Capital + 1, Meta, P, Passos + 1);
        false -> uma_corrida(Capital - 1, Meta, P, Passos + 1)
    end.
