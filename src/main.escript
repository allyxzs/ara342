#!/usr/bin/env escript
%% -*- coding: utf-8 -*-
%% main.escript — ponto de entrada do ARA 342.
%%
%% Compila os módulos de src/ em memória (sem deixar .beam para trás,
%% como o lançador da família carrega as fontes) e chama a CLI.
%% O `make build` compila para build/ como verificação separada.

main(Argumentos) ->
    io:setopts([{encoding, unicode}]),
    Raiz = filename:dirname(filename:dirname(escript:script_name())),
    Modulos = ["ara342_util", "ara342_markov", "ara342_poisson",
               "ara342_filas", "ara342_montecarlo", "ara342_json",
               "ara342_svg", "ara342_demo", "ara342_web",
               "ara342_cli"],
    [carregar(Raiz, Modulo) || Modulo <- Modulos],
    Codigo = ara342_cli:main(Argumentos),
    erlang:halt(Codigo, [{flush, true}]).

carregar(Raiz, Modulo) ->
    Caminho = filename:join([Raiz, "src", Modulo ++ ".erl"]),
    {ok, Nome, Binario} = compile:file(Caminho, [binary, report_errors]),
    {module, Nome} = code:load_binary(Nome, Caminho, Binario),
    ok.
