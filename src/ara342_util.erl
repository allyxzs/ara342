%% -*- coding: utf-8 -*-
%% ara342_util.erl — utilidades de formatação e leitura de números.
%%
%% Linguagem principal: Erlang.

-module(ara342_util).

-export([formatar/2, formatar/1, ler_numero/1, ler_inteiro/1]).

%% Formata um número com o número de casas decimais pedido, sempre com
%% ponto decimal (determinístico, independente de locale).
formatar(Numero, Casas) ->
    lists:flatten(io_lib:format("~." ++ integer_to_list(Casas) ++ "f",
                                [float(Numero)])).

formatar(Numero) ->
    formatar(Numero, 6).

%% Lê "2", "2.5" ou "-0.5" como float; devolve erro para o resto.
ler_numero(Texto) ->
    case string:to_float(Texto) of
        {Valor, ""} ->
            {ok, Valor};
        _ ->
            case string:to_integer(Texto) of
                {Valor, ""} -> {ok, float(Valor)};
                _ -> {error, numero_invalido}
            end
    end.

%% Lê um inteiro (aceita "5" e também "5.0" com valor inteiro).
ler_inteiro(Texto) ->
    case string:to_integer(Texto) of
        {Valor, ""} ->
            {ok, Valor};
        _ ->
            case ler_numero(Texto) of
                {ok, Valor} when Valor == trunc(Valor) ->
                    {ok, trunc(Valor)};
                _ ->
                    {error, numero_invalido}
            end
    end.
