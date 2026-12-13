local _,A=...
local L=A.L

-- The "Legendary" card on the Raids page: everything known about Taldramir, the Whispering Wood
-- (13 Dec 2026). Sources: Warcraft Tavern (dev podcast, 3 Dec), Icy Veins (Hyjal Summit overview,
-- datamining article on beta build 1.60.1.69977), Expcarry (legendary roundup).

local CONFIRMED={
    "Forever's first legendary is Taldramir, the Whispering Wood: a two-handed staff, shown in a livestream right before launch.",
    "The developers say it is made for healers, and that getting it will be a lot of work, not only for the player but for their whole guild.",
    "The chain starts with Twisted Bough of the World Tree, an epic staff that drops from Nythus the Dreambound (first seen 13 Dec). It becomes the Bough of the World Tree and in the end Taldramir.",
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
-- The staff, its earlier forms and the items around it (Wowhead Forever, legendary items list).
local STAFF={
    {id=266151,name="Twisted Bough of the World Tree",quality=4,source="nythus"},
    {id=266152,name="Bough of the World Tree",quality=4,source="bough"},
    {id=266153,name="Taldramir, the Whispering Wood",quality=5,source="staff"},
}
-- Six vessels, one per profession: the recipe and what it makes.
local VESSELS={
    {id=266132,name="Recipe: Blessed Moonwell Water",quality=5,prof="Alchemy",makes=266144,makesName="Blessed Moonwell Water"},
    {id=266133,name="Plans: Dark Iron Brazier",quality=5,prof="Blacksmithing",makes=266145,makesName="Dark Iron Brazier"},
    {id=266134,name="Formula: Wisplight Lantern",quality=5,prof="Enchanting",makes=266146,makesName="Wisplight Lantern"},
    {id=266135,name="Schematic: Moongazer's Lens",quality=5,prof="Engineering",makes=266147,makesName="Moongazer's Lens"},
    {id=266136,name="Pattern: Drums of Glory",quality=5,prof="Leatherworking",makes=266149,makesName="Drums of Glory"},
    {id=266137,name="Pattern: Shroud of Stars",quality=5,prof="Tailoring",makes=266150,makesName="Shroud of Stars"},
}
local OTHERS={
    {id=268605,name="Letter of Recommendation: Alchemy",quality=5},
    {id=268606,name="Letter of Recommendation: Blacksmithing",quality=5},
    {id=268607,name="Letter of Recommendation: Enchanting",quality=5},
    {id=268608,name="Letter of Recommendation: Engineering",quality=5},
    {id=268609,name="Letter of Recommendation: Leatherworking",quality=5},
    {id=268610,name="Letter of Recommendation: Tailoring",quality=5},
    {id=266436,name="Undying Leaf",quality=5},
    {id=266437,name="Stray Wisp Essence",quality=5},
    {id=271789,name="Nordrassil's Hope",quality=5},
}
local SOURCE_TEXT={nythus="Drops from Nythus the Dreambound",bough="The bough after the ritual",staff="Legendary staff"}

local NOT_PART={
    "Gift of Cenarius from Hyjal Summit trash shares its name with a ritual spell, but it is a toy that turns you into a treant for 5 minutes.",
}

-- Headings and card text in every language; the details stay English like the raid guides.
local T={
    ["Legendary"]={deDE="Legendär",frFR="Légendaire",esES="Legendario",esMX="Legendario",itIT="Leggendario",ptBR="Lendário",ruRU="Легендарное",koKR="전설",zhCN="传说",zhTW="傳說"},
    ["Confirmed"]={deDE="Bestätigt",frFR="Confirmé",esES="Confirmado",esMX="Confirmado",itIT="Confermato",ptBR="Confirmado",ruRU="Подтверждено",koKR="확인됨",zhCN="已确认",zhTW="已確認"},
    ["Datamined from the beta (may change)"]={deDE="Aus der Beta ausgelesen (kann sich ändern)",frFR="Extrait de la bêta (peut changer)",esES="Extraído de la beta (puede cambiar)",esMX="Extraído de la beta (puede cambiar)",itIT="Estratto dalla beta (può cambiare)",ptBR="Extraído do beta (pode mudar)",ruRU="Найдено в данных беты (может измениться)",koKR="베타 데이터에서 찾음(바뀔 수 있음)",zhCN="从测试版数据中挖掘（可能会变）",zhTW="從測試版資料中挖掘（可能會變）"},
    ["The staff"]={deDE="Der Stab",frFR="Le bâton",esES="El bastón",esMX="El bastón",itIT="Il bastone",ptBR="O cajado",ruRU="Посох",koKR="지팡이",zhCN="法杖",zhTW="法杖"},
    ["Six vessels, one per profession"]={deDE="Sechs Gefäße, eins pro Beruf",frFR="Six réceptacles, un par métier",esES="Seis recipientes, uno por profesión",esMX="Seis recipientes, uno por profesión",itIT="Sei recipienti, uno per professione",ptBR="Seis recipientes, um por profissão",ruRU="Шесть сосудов, по одному на профессию",koKR="전문 기술마다 하나씩, 그릇 여섯 개",zhCN="六个容器，每个专业一个",zhTW="六個容器，每個專業一個"},
    ["Other legendary items"]={deDE="Weitere legendäre Gegenstände",frFR="Autres objets légendaires",esES="Otros objetos legendarios",esMX="Otros objetos legendarios",itIT="Altri oggetti leggendari",ptBR="Outros itens lendários",ruRU="Другие легендарные предметы",koKR="그 밖의 전설 아이템",zhCN="其他传说物品",zhTW="其他傳說物品"},
    ["Drops from Nythus the Dreambound"]={deDE="Droppt von Nythus the Dreambound",frFR="Butin de Nythus the Dreambound",esES="Lo suelta Nythus the Dreambound",esMX="Lo suelta Nythus the Dreambound",itIT="Bottino di Nythus the Dreambound",ptBR="Saque de Nythus the Dreambound",ruRU="Добыча с Nythus the Dreambound",koKR="Nythus the Dreambound에게서 획득",zhCN="Nythus the Dreambound掉落",zhTW="Nythus the Dreambound掉落"},
    ["The bough after the ritual"]={deDE="Der Ast nach dem Ritual",frFR="La branche après le rituel",esES="La rama tras el ritual",esMX="La rama tras el ritual",itIT="Il ramo dopo il rituale",ptBR="O galho após o ritual",ruRU="Ветвь после ритуала",koKR="의식 후의 가지",zhCN="仪式后的树枝",zhTW="儀式後的樹枝"},
    ["Legendary staff"]={deDE="Legendärer Stab",frFR="Bâton légendaire",esES="Bastón legendario",esMX="Bastón legendario",itIT="Bastone leggendario",ptBR="Cajado lendário",ruRU="Легендарный посох",koKR="전설 지팡이",zhCN="传说法杖",zhTW="傳說法杖"},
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
    y=Heading(content,y,width,L["The staff"])
    local staff={}
    for i,item in ipairs(STAFF) do staff[i]={id=item.id,name=item.name,quality=item.quality,costText=L[SOURCE_TEXT[item.source]]} end
    y=A.LootGrid(content,8,y,width-16,staff)-10
    y=Heading(content,y,width,L["Confirmed"])
    y=Lines(content,y,width,CONFIRMED)
    y=Heading(content,y,width,L["Datamined from the beta (may change)"])
    y=Lines(content,y,width,DATAMINED)
    y=Heading(content,y,width,L["Six vessels, one per profession"])
    local vessels={}
    for i,item in ipairs(VESSELS) do
        local prof=L[item.prof]
        vessels[i]={id=item.id,name=item.name,quality=item.quality,costText=prof,
            pair={id=item.makes,name=item.makesName,quality=5,source=L["Made with this recipe."]}}
    end
    y=A.LootGrid(content,8,y,width-16,vessels)-10
    y=Heading(content,y,width,L["Other legendary items"])
    local others={}
    for i,item in ipairs(OTHERS) do others[i]={id=item.id,name=item.name,quality=item.quality} end
    y=A.LootGrid(content,8,y,width-16,others)-10
    y=Heading(content,y,width,L["Not part of it"])
    y=Lines(content,y,width,NOT_PART)
    local src=A.PoolText(content,"GameFontDisableSmall",8,y,width-16,"Warcraft Tavern · Icy Veins · Expcarry · 13 Dec 2026")
    src:SetWordWrap(true)
    y=y-20
    content:SetHeight(math.max(1,-y+8))
end
