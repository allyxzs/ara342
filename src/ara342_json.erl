%% -*- coding: utf-8 -*-
%% ara342_json.erl — construção de JSON à mão, sem biblioteca externa.
%%
%% Cada função devolve um trecho de JSON já renderizado como texto;
%% objeto/1 monta o objeto final a partir de pares {Chave, Trecho}.

-module(ara342_json).

-export([texto/1, numero/1, booleano/1, lista_numeros/1,
         lista_textos/1, objeto/1]).

texto(Texto) ->
    "\"" ++ escapar(Texto) ++ "\"".

escapar(Texto) ->
    lists:flatmap(
      fun($") -> "\\\"";
         ($\\) -> "\\\\";
         ($\n) -> "\\n";
         ($\r) -> "\\r";
         ($\t) -> "\\t";
         (C) when C < 32 ->
              lists:flatten(io_lib:format("\\u~4.16.0b", [C]));
         (C) -> [C]
      end, Texto).

%% Inteiros como inteiros; floats com 6 casas decimais.
numero(Valor) when is_integer(Valor) ->
    integer_to_list(Valor);
numero(Valor) ->
    ara342_util:formatar(Valor, 6).

booleano(true) -> "true";
booleano(false) -> "false".

lista_numeros(Valores) ->
    "[" ++ juntar([numero(V) || V <- Valores]) ++ "]".

lista_textos(Textos) ->
    "[" ++ juntar([texto(T) || T <- Textos]) ++ "]".

objeto(Pares) ->
    "{" ++ juntar([texto(Chave) ++ ": " ++ Trecho
                   || {Chave, Trecho} <- Pares]) ++ "}".

juntar([]) -> "";
juntar([Um]) -> Um;
juntar([Primeiro | Resto]) -> Primeiro ++ ", " ++ juntar(Resto).
