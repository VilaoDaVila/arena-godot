class_name TelemetriaConfig
extends RefCounted
## Para onde vai o registro de cada luta (25/12/2026). Com URL ou CHAVE vazia, nada é enviado.
## A CHAVE é a pública (publishable) do Supabase: pode ficar no jogo, porque a tabela só aceita gravar, nunca ler.
## NUNCA ponha aqui a chave secreta (secret / service_role).

const URL := "https://aqeijeenxzxugyxddpdf.supabase.co"
const CHAVE := "sb_publishable_HDjWzSNZ3B0YX2miHXQveA_wJKrlusE"
const LUTAS := "lutas"
const ESCOLHAS := "escolhas"
const FILA_MAX := 50  # lutas guardadas sem internet; passando disso, as mais antigas saem
const ESPERA := 15.0  # s até desistir de um envio (ele fica na fila)
