%% -*- coding: utf-8 -*-
%% ara342_filas.erl — fila M/M/1 (nascimento-morte).
%%
%% Chegadas de Poisson com taxa λ, atendimento exponencial com taxa μ,
%% um servidor, fila infinita. Com ρ = λ/μ < 1:
%%
%%   P0 = 1 - ρ            probabilidade de sistema vazio
%%   Pn = (1 - ρ) ρ^n      distribuição estacionária
%%   L  = ρ/(1 - ρ)        número médio no sistema
%%   Lq = ρ²/(1 - ρ)       número médio na fila
%%   W  = L/λ,  Wq = Lq/λ  tempos médios (lei de Little)
%%
%% Se λ >= μ a fila explode: erro claro, sem fingir estacionária.
%% A simulação de eventos discretos (semente fixa) confere o L teórico.

-module(ara342_filas).

-export([mm1/2, probabilidade_n/3, simular/4]).

mm1(Lambda, Mu) when Lambda =< 0.0; Mu =< 0.0 ->
    {error, taxas_devem_ser_positivas};
mm1(Lambda, Mu) when Lambda >= Mu ->
    {error, fila_instavel};
mm1(Lambda, Mu) ->
    Rho = Lambda / Mu,
    L = Rho / (1.0 - Rho),
    Lq = Rho * Rho / (1.0 - Rho),
    {ok, #{rho => Rho,
           p0 => 1.0 - Rho,
           l => L,
           lq => Lq,
           w => L / Lambda,
           wq => Lq / Lambda}}.

probabilidade_n(Lambda, Mu, N) ->
    Rho = Lambda / Mu,
    (1.0 - Rho) * math:pow(Rho, N).

%% Simulação de eventos discretos com Clientes chegadas (semente fixa).
%% Devolve {LEmpirico, WEempirico}: média temporal do número no sistema
%% e tempo médio de permanência de cada cliente.
simular(Lambda, Mu, Clientes, Semente) ->
    rand:seed(exsss, Semente),
    Chegadas = chegadas(Lambda, Clientes, 0.0, []),
    Partidas = partidas(Mu, Chegadas, 0.0, []),
    Fim = lists:last(Partidas),
    Area = area_sob_curva(eventos(Chegadas, Partidas)),
    Permanencias = [P - C || {C, P} <- lists:zip(Chegadas, Partidas)],
    {Area / Fim, lists:sum(Permanencias) / Clientes}.

chegadas(_Lambda, 0, _Agora, Acumuladas) ->
    lists:reverse(Acumuladas);
chegadas(Lambda, Restam, Agora, Acumuladas) ->
    Proxima = Agora + ara342_poisson:exponencial(Lambda),
    chegadas(Lambda, Restam - 1, Proxima, [Proxima | Acumuladas]).

%% Cada cliente sai depois de atendido; o servidor atende um por vez,
%% na ordem de chegada (FCFS).
partidas(_Mu, [], _ServidorLivre, Acumuladas) ->
    lists:reverse(Acumuladas);
partidas(Mu, [Chegada | Resto], ServidorLivre, Acumuladas) ->
    Inicio = max(Chegada, ServidorLivre),
    Saida = Inicio + ara342_poisson:exponencial(Mu),
    partidas(Mu, Resto, Saida, [Saida | Acumuladas]).

%% Eventos ordenados: {Tempo, +1 chegada | -1 partida}.
eventos(Chegadas, Partidas) ->
    lists:sort([{T, 1} || T <- Chegadas] ++ [{T, -1} || T <- Partidas]).

%% Integral do número de clientes no sistema ao longo do tempo.
area_sob_curva(Eventos) ->
    area_sob_curva(Eventos, 0.0, 0, 0.0).

area_sob_curva([], _UltimoTempo, _NoSistema, Area) ->
    Area;
area_sob_curva([{Tempo, Delta} | Resto], UltimoTempo, NoSistema, Area) ->
    area_sob_curva(Resto, Tempo, NoSistema + Delta,
                   Area + NoSistema * (Tempo - UltimoTempo)).
