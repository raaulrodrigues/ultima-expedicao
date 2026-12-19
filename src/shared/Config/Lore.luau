--!strict
-- Diários da Expedição Aurora, a equipe da Fundação Horizonte que desceu antes
-- e nunca voltou. Cada diário achado revela, para quem lê, o próximo trecho que
-- essa pessoa ainda não conhece. Ficam salvos no perfil (loreFound).
export type Entry = { id: string, title: string, author: string, text: string }

local List: { Entry } = {
	{
		id = "aurora01",
		title = "Dia 1: a descida",
		author = "Dra. Inês Vasco, geóloga-chefe",
		text = "O elevador levou onze minutos para chegar ao fundo. Onze. A Fundação disse que seriam três. Os cristais aqui embaixo brilham sozinhos, sem fonte de luz nenhuma. O Tomás já quer levar um para casa. Eu quero entender por que eles pulsam.",
	},
	{
		id = "aurora02",
		title = "Relatório de segurança",
		author = "Cabo Lúcia Moraes",
		text = "Ouvimos algo se arrastando atrás da parede leste. Quando apontei a lanterna, parou. Quando apaguei, voltou. Recomendo que ninguém ande sozinho. Recomendo também que ninguém quebre cristal à toa: o barulho parece chamar coisas.",
	},
	{
		id = "aurora03",
		title = "Trilhos velhos",
		author = "Tomás \"Faísca\" Ribeiro, engenheiro",
		text = "Achei trilhos e vagonetes aqui embaixo. Não são nossos. A madeira é mais antiga que a Fundação inteira. Alguém minerou o Abismo antes da gente e deixou tudo para trás no meio do turno, com as lanternas ainda penduradas.",
	},
	{
		id = "aurora04",
		title = "Mapa incompleto",
		author = "Benício Prado, cartógrafo",
		text = "Desenhei esta galeria três vezes e as três saíram diferentes. Ou estou cansado, ou as passagens mudam quando ninguém está olhando. Vou marcar as paredes com giz amarelo e conferir amanhã.",
	},
	{
		id = "aurora05",
		title = "Âmbar",
		author = "Dra. Inês Vasco, geóloga-chefe",
		text = "Encontramos âmbar nas galerias alagadas. Dentro de uma das pedras há um inseto do tamanho da minha mão, com olhos demais. Está fossilizado há milhões de anos. Tenho quase certeza de que ele piscou.",
	},
	{
		id = "aurora06",
		title = "Não olhe, não vire as costas",
		author = "Cabo Lúcia Moraes",
		text = "Tem uma coisa alta no Veio Profundo. Enquanto você olha para ela, ela não se mexe. Perdemos o Benício quando ele se virou para ajudar o Tomás com a mochila. Um segundo. Foi só um segundo.",
	},
	{
		id = "aurora07",
		title = "Memorando interno",
		author = "Diretoria da Fundação Horizonte",
		text = "Confirmamos o sinal da Expedição Aurora vindo de uma profundidade maior do que qualquer poço que escavamos. Autorizamos novas descidas. Prioridade: cristais raros. Segunda prioridade: localizar a equipe. Nesta ordem.",
	},
	{
		id = "aurora08",
		title = "Última página",
		author = "Tomás \"Faísca\" Ribeiro, engenheiro",
		text = "A Inês desceu mais um nível sozinha. Disse que os cristais estão cantando e que ela entende a letra. Vou atrás dela. Se alguém achar isto, não faça barulho, não ande sozinho e volte para o elevador antes que o Abismo perceba que você está aqui.",
	},
}

local ById: { [string]: Entry } = {}
for _, entry in List do
	ById[entry.id] = entry
end

return table.freeze({
	List = List,
	ById = ById,
})
