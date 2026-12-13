local _,A=...
local L=A.L

-- The "Legendary" card on the Raids page: everything known about Taldramir, the Whispering Wood
-- (13 Dec 2026). Sources: Warcraft Tavern (dev podcast, 3 Dec), Icy Veins (Hyjal Summit overview,
-- datamining article on beta build 1.60.1.69977), Expcarry (legendary roundup).

local CONFIRMED={
    "Forever's first legendary is Taldramir, the Whispering Wood: a two-handed staff, shown in a livestream right before launch.",
    "The developers say it is made for healers, and that getting it will be a lot of work, not only for the player but for their whole guild.",
    "It is tied to Hyjal Summit and the Barrow Deeps. Blizzard's roadmap puts the legendary questline in the Spring 2027 update.",
    "Item level, stats, its effect and which classes can use it are not known yet.",
}
local DATAMINED={
    "A Cenarion Circle ritual at a moonwell: the Bough of the World Tree is equipped and six vessels empower it (Lunar and Umbral Suffusion, First Ward).",
    "At Nordrassil a branch is empowered with Stormwraith's power (Stormcharged). In Hyjal Summit, Stormwraith shares health with Sylvestris Dusksong (Everlasting Bond), possibly a hard mode.",
    "Steps in Moonglade (a satyr in the Starfall Barrow Den), Un'Goro Crater (a pylon puzzle) and a solo fight at Archimonde's Fall.",
    "Quest checks for six professions: Alchemy, Blacksmithing, Enchanting, Engineering (parts), Leatherworking and Tailoring.",
    "Item names: Nordrassil Root Cap, Pylon Fragment, Pylon Shard, Pile of Pylon Parts, Wind-Infused Bough, Roots Within Stone, Pristine Fel-Slime Crystal, Fel Ash Experimentation Notes.",
    "A quest item record lists Priest, Shaman and Druid.",
}
local NOT_PART={
    "Gift of Cenarius from Hyjal Summit trash shares its name with a ritual spell, but it is a toy that turns you into a treant for 5 minutes.",
}

-- Headings and card text in every language; the details stay English like the raid guides.
local T={
    ["Legendary"]={deDE="Legendär",frFR="Légendaire",esES="Legendario",esMX="Legendario",itIT="Leggendario",ptBR="Lendário",ruRU="Легендарное",koKR="전설",zhCN="传说",zhTW="傳說"},
    ["Confirmed"]={deDE="Bestätigt",frFR="Confirmé",esES="Confirmado",esMX="Confirmado",itIT="Confermato",ptBR="Confirmado",ruRU="Подтверждено",koKR="확인됨",zhCN="已确认",zhTW="已確認"},
    ["Datamined from the beta (may change)"]={deDE="Aus der Beta ausgelesen (kann sich ändern)",frFR="Extrait de la bêta (peut changer)",esES="Extraído de la beta (puede cambiar)",esMX="Extraído de la beta (puede cambiar)",itIT="Estratto dalla beta (può cambiare)",ptBR="Extraído do beta (pode mudar)",ruRU="Найдено в данных беты (может измениться)",koKR="베타 데이터에서 찾음(바뀔 수 있음)",zhCN="从测试版数据中挖掘（可能会变）",zhTW="從測試版資料中挖掘（可能會變）"},
    ["Not part of it"]={deDE="Gehört nicht dazu",frFR="N'en fait pas partie",esES="No forma parte",esMX="No forma parte",itIT="Non ne fa parte",ptBR="Não faz parte",ruRU="Не связано",koKR="관련 없음",zhCN="与之无关",zhTW="與之無關"},
    ["Spring 2027"]={deDE="Frühjahr 2027",frFR="Printemps 2027",esES="Primavera de 2027",esMX="Primavera de 2027",itIT="Primavera 2027",ptBR="Primavera de 2027",ruRU="Весна 2027",koKR="2027년 봄",zhCN="2027年春季",zhTW="2027年春季"},
    ["Healer staff · questline in the Spring 2027 update"]={deDE="Heilerstab · Questreihe im Update im Frühjahr 2027",frFR="Bâton de soigneur · suite de quêtes avec la mise à jour du printemps 2027",esES="Bastón de sanador · cadena de misiones en la actualización de primavera de 2027",esMX="Bastón de sanador · cadena de misiones en la actualización de primavera de 2027",itIT="Bastone da guaritore · catena di missioni con l'aggiornamento di primavera 2027",ptBR="Cajado de curador · série de missões na atualização da primavera de 2027",ruRU="Посох лекаря · цепочка заданий в весеннем обновлении 2027",koKR="치유 지팡이 · 2027년 봄 업데이트의 퀘스트 라인",zhCN="治疗法杖 · 任务线随2027年春季更新推出",zhTW="治療法杖 · 任務線隨2027年春季更新推出"},
    ["Everything known about Taldramir, the Whispering Wood, Forever's first legendary."]={deDE="Alles, was über Taldramir, the Whispering Wood bekannt ist, die erste Legendary von Forever.",frFR="Tout ce qu'on sait de Taldramir, the Whispering Wood, le premier légendaire de Forever.",esES="Todo lo que se sabe de Taldramir, the Whispering Wood, el primer legendario de Forever.",esMX="Todo lo que se sabe de Taldramir, the Whispering Wood, el primer legendario de Forever.",itIT="Tutto ciò che si sa di Taldramir, the Whispering Wood, il primo leggendario di Forever.",ptBR="Tudo o que se sabe sobre Taldramir, the Whispering Wood, o primeiro lendário de Forever.",ruRU="Всё, что известно о Taldramir, the Whispering Wood, первом легендарном предмете Forever.",koKR="Forever의 첫 전설 아이템 Taldramir, the Whispering Wood에 대해 알려진 모든 것.",zhCN="关于Forever首件传说Taldramir, the Whispering Wood的全部已知信息。",zhTW="關於Forever首件傳說Taldramir, the Whispering Wood的全部已知資訊。"},
}
for key,texts in pairs(T) do
    for locale,text in pairs(texts) do
        A.locales[locale]=A.locales[locale] or {}
        A.locales[locale][key]=A.locales[locale][key] or text
    end
end

local NAME="Taldramir, the Whispering Wood"
local LEGENDARY_COLOR={1,0.5,0}

local function Heading(content,y,width,text)
    local label=A.PoolText(content,"GameFontNormal",8,y,width-16,text)
    local rule=A.PoolTexture and A.PoolTexture(content,"BACKGROUND")
    if rule then
        rule:ClearAllPoints()
        rule:SetPoint("TOPLEFT",content,"TOPLEFT",8,y-17)
        rule:SetSize(width-16,1)
        rule:SetColorTexture(1,0.5,0,0.3)
    end
    return y-24
end

local function Lines(content,y,width,list,font)
    for _,line in ipairs(list) do
        local text=A.PoolText(content,font or "GameFontHighlightSmall",14,y,width-30,"· "..line)
        text:SetWordWrap(true)
        y=y-math.max(12,text:GetStringHeight())-5
    end
    return y-8
end

function A.LegendaryName() return NAME end

function A.RenderRaidLegendary(page)
    local content=page.content
    local width=math.max(560,content:GetWidth())
    local y=-8
    local title=A.PoolText(content,"GameFontNormalLarge",8,y,width-16,NAME)
    title:SetTextColor(LEGENDARY_COLOR[1],LEGENDARY_COLOR[2],LEGENDARY_COLOR[3])
    y=y-24
    y=Heading(content,y,width,L["Confirmed"])
    y=Lines(content,y,width,CONFIRMED)
    y=Heading(content,y,width,L["Datamined from the beta (may change)"])
    y=Lines(content,y,width,DATAMINED)
    y=Heading(content,y,width,L["Not part of it"])
    y=Lines(content,y,width,NOT_PART)
    local src=A.PoolText(content,"GameFontDisableSmall",8,y,width-16,"Warcraft Tavern · Icy Veins · Expcarry · 13 Dec 2026")
    src:SetWordWrap(true)
    y=y-20
    content:SetHeight(math.max(1,-y+8))
end
