%% -*- coding: utf-8 -*-
%% ara342_cli.erl — interface de linha de comando do ARA 342.
%%
%% Comandos:
%%   ara342 --version                  mostra a versão
%%   ara342 demo                       demonstração completa
%%   ara342 markov <exemplo> <passos>  distribuição após n passos
%%   ara342 estacionaria <exemplo>     distribuição estacionária
%%   ara342 ruina <capital> <meta> <p> ruína do jogador
%%   ara342 fila <lambda> <mu>         fila M/M/1
%%   ara342 poisson <taxa> <tempo>     processo de Poisson
%%   ara342 serve [--port 3420]        servidor web em 127.0.0.1
%%
%% Uso inválido imprime a ajuda em pt-BR e sai com código 1.
%% Exemplos de cadeia: clima, ehrenfest.

-module(ara342_cli).

-export([main/1]).

-define(VERSAO, "ARA 342 1.0.0").

main(Argumentos) ->
    io:setopts([{encoding, unicode}]),
    executar(Argumentos).

executar(["--version"]) -> imprimir(?VERSAO), 0;
executar(["-v"]) -> imprimir(?VERSAO), 0;
executar(["versao"]) -> imprimir(?VERSAO), 0;
executar(["--help"]) -> ajuda(standard_io), 0;
executar(["-h"]) -> ajuda(standard_io), 0;
executar(["ajuda"]) -> ajuda(standard_io), 0;
executar(["demo"]) ->
    io:format("~ts", [ara342_demo:demo_texto()]),
    0;
executar(["markov", Exemplo, PassosTxt]) ->
    comando_markov(Exemplo, PassosTxt);
executar(["estacionaria", Exemplo]) ->
    comando_estacionaria(Exemplo);
executar(["ruina", CapitalTxt, MetaTxt, PTxt]) ->
    comando_ruina(CapitalTxt, MetaTxt, PTxt);
executar(["fila", LambdaTxt, MuTxt]) ->
    comando_fila(LambdaTxt, MuTxt);
executar(["poisson", TaxaTxt, TempoTxt]) ->
    comando_poisson(TaxaTxt, TempoTxt);
executar(["serve" | Opcoes]) ->
    comando_serve(Opcoes);
executar([]) ->
    erro_uso("nenhum comando informado.");
executar([Comando | _]) ->
    erro_uso("comando desconhecido: " ++ Comando).

%% ------------------------------------------------------------------

comando_markov(Exemplo, PassosTxt) ->
    case {ara342_markov:exemplo(Exemplo),
          ara342_util:ler_inteiro(PassosTxt)} of
        {{ok, Nomes, P, Inicial}, {ok, Passos}} when Passos >= 0 ->
            V0 = [case I =:= Inicial of
                      true -> 1.0;
                      false -> 0.0
                  end || I <- lists:seq(1, length(Nomes))],
            Distribuicao = ara342_markov:distribuicao_apos(P, V0, Passos),
            imprimir("Exemplo: " ++ Exemplo),
            imprimir("Estado inicial: " ++ lists:nth(Inicial, Nomes)),
            imprimir("Passos: " ++ integer_to_list(Passos)),
            [imprimir("  " ++ Nome ++ ": " ++ f6(Valor))
             || {Nome, Valor} <- lists:zip(Nomes, Distribuicao)],
            0;
        {{error, _}, _} ->
            erro_uso("exemplo desconhecido: " ++ Exemplo
                     ++ ". Disponíveis: clima, ehrenfest.");
        _ ->
            erro_uso("o comando markov espera um exemplo e um número "
                     "de passos >= 0.")
    end.

comando_estacionaria(Exemplo) ->
    case ara342_markov:exemplo(Exemplo) of
        {ok, Nomes, P, _Inicial} ->
            Pi = ara342_markov:estacionaria(P),
            imprimir("Exemplo: " ++ Exemplo),
            imprimir("Distribuição estacionária:"),
            [imprimir("  " ++ Nome ++ ": " ++ f6(Valor))
             || {Nome, Valor} <- lists:zip(Nomes, Pi)],
            0;
        {error, _} ->
            erro_uso("exemplo desconhecido: " ++ Exemplo
                     ++ ". Disponíveis: clima, ehrenfest.")
    end.

comando_ruina(CapitalTxt, MetaTxt, PTxt) ->
    case {ara342_util:ler_inteiro(CapitalTxt),
          ara342_util:ler_inteiro(MetaTxt),
          ara342_util:ler_numero(PTxt)} of
        {{ok, Capital}, {ok, Meta}, {ok, P}}
          when Capital > 0, Meta > Capital, P > 0.0, P < 1.0 ->
            {Sucesso, Duracao} =
                ara342_markov:ruina_formulas(Capital, Meta, P),
            imprimir("Capital: " ++ integer_to_list(Capital)),
            imprimir("Meta: " ++ integer_to_list(Meta)),
            imprimir("p (probabilidade de ganhar 1): " ++ f6(P)),
            imprimir("Probabilidade de sucesso: " ++ f6(Sucesso)),
            imprimir("Duração média (passos): " ++ f6(Duracao)),
            0;
        _ ->
            erro_uso("o comando ruina espera capital, meta e p com "
                     "0 < capital < meta e 0 < p < 1.")
    end.

comando_fila(LambdaTxt, MuTxt) ->
    case {ara342_util:ler_numero(LambdaTxt),
          ara342_util:ler_numero(MuTxt)} of
        {{ok, Lambda}, {ok, Mu}} ->
            case ara342_filas:mm1(Lambda, Mu) of
                {ok, Fila} ->
                    imprimir("λ (chegadas): " ++ f6(Lambda)),
                    imprimir("μ (atendimento): " ++ f6(Mu)),
                    imprimir("ρ = λ/μ: " ++ f6(maps:get(rho, Fila))),
                    imprimir("P0 (sistema vazio): "
                             ++ f6(maps:get(p0, Fila))),
                    imprimir("L (média no sistema): "
                             ++ f6(maps:get(l, Fila))),
                    imprimir("Lq (média na fila): "
                             ++ f6(maps:get(lq, Fila))),
                    imprimir("W (tempo médio no sistema): "
                             ++ f6(maps:get(w, Fila))),
                    imprimir("Wq (tempo médio na fila): "
                             ++ f6(maps:get(wq, Fila))),
                    0;
                {error, fila_instavel} ->
                    erro_uso("fila instável: lambda deve ser menor "
                             "que mu.");
                {error, _} ->
                    erro_uso("as taxas devem ser positivas.")
            end;
        _ ->
            erro_uso("o comando fila espera lambda e mu numéricos.")
    end.

comando_poisson(TaxaTxt, TempoTxt) ->
    case {ara342_util:ler_numero(TaxaTxt),
          ara342_util:ler_numero(TempoTxt)} of
        {{ok, Taxa}, {ok, Tempo}} when Taxa > 0.0, Tempo > 0.0 ->
            {Contagem, _Chegadas, IntervaloMedio} =
                ara342_poisson:simular(Taxa, Tempo, {342, 4, 1}),
            imprimir("Taxa λ: " ++ f6(Taxa)),
            imprimir("Janela t: " ++ f6(Tempo)),
            imprimir("Chegadas simuladas: " ++ integer_to_list(Contagem)),
            imprimir("Esperado λt: " ++ f6(Taxa * Tempo)),
            imprimir("Intervalo médio entre chegadas: "
                     ++ f6(IntervaloMedio)),
            0;
        _ ->
            erro_uso("o comando poisson espera taxa e tempo "
                     "positivos.")
    end.

comando_serve(Opcoes) ->
    case ler_porta(Opcoes, 3420) of
        {ok, Porta} ->
            ara342_web:servir(Porta),
            0;
        {error, Mensagem} ->
            erro_uso(Mensagem)
    end.

ler_porta([], Porta) ->
    {ok, Porta};
ler_porta(["--port", Valor | Resto], _Porta) ->
    case ara342_util:ler_inteiro(Valor) of
        {ok, Porta} when Porta > 0, Porta < 65536 ->
            ler_porta(Resto, Porta);
        _ ->
            {error, "--port espera um número de porta válido."}
    end;
ler_porta([Opcao | _], _Porta) ->
    {error, "opção desconhecida para serve: " ++ Opcao}.

%% ------------------------------------------------------------------

ajuda(Dispositivo) ->
    Linhas =
        ["ARA 342 — Processos Estocásticos em Erlang",
         "\"O acaso, com memória curta.\"",
         "",
         "Uso:",
         "  ara342 --version                  mostra a versão",
         "  ara342 demo                       demonstração completa",
         "  ara342 markov <exemplo> <passos>  distribuição após n passos",
         "  ara342 estacionaria <exemplo>     distribuição estacionária",
         "  ara342 ruina <capital> <meta> <p> ruína do jogador",
         "  ara342 fila <lambda> <mu>         fila M/M/1",
         "  ara342 poisson <taxa> <tempo>     processo de Poisson",
         "  ara342 serve [--port 3420]        servidor web em 127.0.0.1",
         "",
         "Exemplos de cadeia: clima, ehrenfest.",
         "Ex.: ara342 ruina 5 10 0.4"],
    [io:format(Dispositivo, "~ts~n", [Linha]) || Linha <- Linhas],
    ok.

erro_uso(Mensagem) ->
    io:format(standard_error, "Erro: ~ts~n~n", [Mensagem]),
    ajuda(standard_error),
    1.

imprimir(Linha) ->
    io:format("~ts~n", [Linha]).

f6(Valor) ->
    ara342_util:formatar(Valor, 6).
