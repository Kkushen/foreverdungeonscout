local _, A = ...

-- Durotar Supply and Logistics (Horde) and Azeroth Commerce Authority (Alliance) sell the
-- same profession recipes for Merchant's Favor at their camps (Crossroads / Three Corners).
-- Source: wow-professions.com (Forever Merchant's Favor guide), item ids from
-- forever.warcraftdb.com. Columns: standing (4 Neutral, 5 Friendly, 6 Honored), item id,
-- name, quality, Merchant's Favor, profession, skill.
local PROFESSIONS={A="Alchemy",B="Blacksmithing",C="Cooking",E="Enchanting",G="Engineering",L="Leatherworking",T="Tailoring"}
A.RECIPE_PROFESSIONS={"Alchemy","Blacksmithing","Cooking","Enchanting","Engineering","Leatherworking","Tailoring"}

local RECIPES=[[
4	250990	Recipe: Mender's Potion	1	45	A	130
4	250978	Recipe: Spellblasting Potion	1	45	A	135
4	250984	Recipe: Frenzy Potion	1	45	A	140
5	250997	Recipe: Dragonfire Potion	1	120	A	245
6	250995	Recipe: Caustic Smog Potion	1	180	A	265
6	250994	Recipe: Potion of Venomous Blood	1	180	A	275
6	250993	Recipe: Major Mender's Potion	1	180	A	280
6	250998	Recipe: Potion of Elemental Purging	1	180	A	280
6	250981	Recipe: Major Spellblasting Potion	1	180	A	285
6	250987	Recipe: Major Frenzy Potion	1	240	A	290
4	250381	Recipe: Elixir of Lesser Spirit	1	45	A	65
4	250376	Recipe: Lesser Mageblood Elixir	1	45	A	75
4	250388	Recipe: Elixir of Lesser Intellect	1	45	A	95
4	250367	Recipe: Lesser Cleric's Elixir	1	45	A	95
4	250378	Recipe: Lesser Arcane Elixir	1	45	A	120
5	250383	Recipe: Elixir of Greater Spirit	1	120	A	165
5	250377	Recipe: Greater Mageblood Elixir	1	120	A	175
5	250369	Recipe: Greater Cleric's Elixir	1	120	A	195
5	250371	Recipe: Elixir of Greater Fortitude	1	120	A	200
6	250365	Recipe: Elixir of the Phalanx	1	180	A	250
6	250364	Recipe: Elixir of Cunning	1	180	A	275
6	250386	Recipe: Elixir of Ferocity	1	180	A	275
6	250374	Recipe: Elixir of Sages	1	180	A	275
6	250384	Recipe: Elixir of the Whale	1	180	A	275
6	250373	Recipe: Elixir of the Owl	1	180	A	280
6	250379	Recipe: Elixir of Nature Power	1	180	A	285
6	250372	Recipe: Elixir of Wicked Regeneration	1	180	A	285
6	250387	Recipe: Elixir of the Grizzly	1	240	A	300
4	249885	Recipe: Venomous Smoothie	1	30	C	25
4	249886	Recipe: Slimy Smoothie	1	30	C	100
4	249887	Recipe: Mrrggl Smrrthle	1	30	C	125
5	249888	Recipe: Calcified Smoothie	1	60	C	180
5	249889	Recipe: Spicy Smoothie	1	60	C	200
6	249890	Recipe: Wicked Smoothie	1	90	C	250
5	249504	Formula: Enchant Necklace - Agility	2	120	E	210
5	249505	Formula: Enchant Necklace - Deflection	2	120	E	210
5	249503	Formula: Enchant Necklace - Healing Power	2	120	E	210
5	249502	Formula: Enchant Necklace - Spell Power	2	120	E	210
5	249496	Formula: Enchant Necklace - Strength	2	120	E	210
4	249479	Formula: Enchant Weapon - Insight	2	45	E	140
4	249480	Formula: Enchant Weapon - Recovery	2	45	E	140
4	249481	Formula: Enchant Weapon - Revelation	2	45	E	140
6	249526	Formula: Enchant 2H Weapon - Mighty Healing Power	2	240	E	300
6	249525	Formula: Enchant 2H Weapon - Mighty Spell Power	2	240	E	300
6	274394	Formula: Enchant 2H Weapon - Spellblasting	3	240	E	300
5	249510	Formula: Enchant Chest - Absorption	2	120	E	220
6	274401	Formula: Enchant Bracer - Greater Spellpower	3	240	E	300
6	249539	Formula: Enchant Bracer - Superior Deflection	2	240	E	300
6	249538	Formula: Enchant Bracer - Superior Intellect	2	240	E	300
6	274399	Formula: Enchant Cloak - Agility	3	240	E	300
6	249534	Formula: Enchant Gloves - Arcane Power	2	240	E	300
6	249536	Formula: Enchant Gloves - Holy Power	2	240	E	300
6	249535	Formula: Enchant Gloves - Natural Power	2	240	E	300
6	274398	Formula: Enchant Gloves - Superior Strength	3	240	E	300
6	274393	Formula: Enchant Off Hand - Wisdom	3	240	E	300
4	249476	Formula: Mystic Mushroom	3	45	E	130
4	249478	Formula: Polished Driftwood Icon	3	45	E	130
4	249477	Formula: Tenets of the Silver Hand	3	45	E	130
5	249494	Formula: Libram of Invocation	3	120	E	210
5	249493	Formula: Talons of Wrath	3	120	E	210
5	249495	Formula: Totem of Ancestral Protection	3	120	E	210
6	249529	Formula: Idol of the Dream	3	240	E	300
6	249530	Formula: Libram of Holy Alacrity	3	240	E	300
6	249532	Formula: Totem of Thunder	3	240	E	300
4	249482	Formula: Glimmering Staff	3	45	E	140
4	249484	Formula: Orb of Mystic Insight	3	45	E	140
4	249485	Formula: Orb of Souls	3	45	E	140
4	249483	Formula: Soulstaff	3	45	E	140
5	249507	Formula: Dreamstaff	3	120	E	220
5	249506	Formula: Radiant Staff	3	120	E	220
5	249508	Formula: Truesilver Conduit	3	120	E	220
5	249509	Formula: Twisting Essence Jar	3	120	E	220
6	249537	Formula: Brilliant Wand	3	180	E	275
4	264202	Schematic: SAF-T Dynamite	1	45	G	25
4	264203	Schematic: SAF-T Copper Bomb	1	45	G	55
4	264205	Schematic: EZ-Thro Copper Bomb XL	1	45	G	130
4	285285	Schematic: Satchel of Copper Bombs	2	45	G	85
5	285286	Schematic: Satchel of Bronze Bombs	2	180	G	165
6	285287	Schematic: Satchel of Iron Bombs	2	270	G	230
6	285288	Schematic: Satchel of Dark Iron Bombs	2	270	G	285
5	280323	Schematic: Clanking Cord	2	180	G	175
5	280322	Schematic: Gizmo Girdle	2	180	G	175
5	280321	Schematic: Whimsical Waistwrap	2	180	G	175
5	280326	Schematic: Bent Goggles	2	180	G	200
5	280328	Schematic: Dented Goggles	2	180	G	200
5	280325	Schematic: Floppy Goggles	2	180	G	200
5	280327	Schematic: Stuckbutton Goggles	2	180	G	200
6	264216	Schematic: Emergency Field Cloak	1	270	G	225
6	264220	Schematic: SAF-T Disposable Parachute	1	270	G	250
6	264234	Schematic: Gnomish Poultryizer	1	360	G	300
6	264217	Schematic: Compact Critter Carrier	1	270	G	225
6	264237	Schematic: Stealthman 52	1	360	G	300
6	264235	Schematic: Ultralight Goblin Glider	1	360	G	300
6	264232	Schematic: Ultrasafe Rechargeable Battery	1	360	G	300
4	264201	Schematic: SAF-T Tabs	1	45	G	25
4	264204	Schematic: EZ-Thro Wrap	1	45	G	100
4	264206	Schematic: No Slip SAF-T Padding	1	45	G	145
5	264209	Schematic: SAF-T Bell	1	180	G	175
5	264211	Schematic: EZ-Thro Fireproof Fuse	1	180	G	190
5	252834	Pattern: Forceful Thick Armor Kit	2	60	L	185
6	252941	Pattern: Mystic Rugged Armor Kit	2	90	L	235
5	254036	Pattern: Mageweave Reagent Bag	2	60	T	190
5	254080	Pattern: Runecloth Reagent Bag	2	60	T	215
4	251366	Plans: Guard's Chain Belt	3	30	B	45
4	251361	Plans: Guard's Gloves	3	30	B	80
4	251356	Plans: Guard's Boots	3	30	B	85
4	251381	Plans: Guard's Silvered Chain Helm	3	30	B	95
4	251371	Plans: Guard's Silvered Chain Shirt	3	30	B	110
4	251376	Plans: Guard's Silvered Chain Leggings	3	30	B	125
5	251419	Plans: Sentinel's Gauntlet	3	60	B	175
5	251429	Plans: Sentinel's Pauldrons	3	60	B	210
6	251434	Plans: Sentinel's Wristguard	3	90	B	225
6	251414	Plans: Sentinel's Sabatons	3	90	B	240
6	251424	Plans: Sentinel's Waistguard	3	90	B	250
4	251365	Plans: Veteran's Chain Belt	3	30	B	45
4	251360	Plans: Veteran's Gloves	3	30	B	80
4	251355	Plans: Veteran's Boots	3	30	B	85
4	251380	Plans: Veteran's Silvered Chain Helm	3	30	B	95
4	251370	Plans: Veteran's Silvered Chain Shirt	3	30	B	110
4	251375	Plans: Veteran's Silvered Chain Leggings	3	30	B	125
5	251418	Plans: Officer's Gauntlet	3	60	B	175
5	251428	Plans: Officer's Pauldrons	3	60	B	210
6	251433	Plans: Officer's Wristguard	3	90	B	225
6	251413	Plans: Officer's Sabatons	3	90	B	240
6	251423	Plans: Officer's Waistguard	3	90	B	250
4	251368	Plans: Acolyte's Chain Belt	3	30	B	45
4	251363	Plans: Acolyte's Gloves	3	30	B	80
4	251358	Plans: Acolyte's Boots	3	30	B	85
4	251383	Plans: Acolyte's Silvered Chain Helm	3	30	B	95
4	251373	Plans: Acolyte's Silvered Chain Shirt	3	30	B	110
4	251378	Plans: Acolyte's Silvered Chain Leggings	3	30	B	125
5	251421	Plans: Prefect's Gauntlet	3	60	B	175
5	251431	Plans: Prefect's Pauldrons	3	60	B	210
6	251436	Plans: Prefect's Wristguard	3	90	B	225
6	251416	Plans: Prefect's Sabatons	3	90	B	240
6	251426	Plans: Prefect's Waistguard	3	90	B	250
4	251367	Plans: Protector's Chain Belt	3	30	B	45
4	251362	Plans: Protector's Gloves	3	30	B	80
4	251357	Plans: Protector's Boots	3	30	B	85
4	251382	Plans: Protector's Silvered Chain Helm	3	30	B	95
4	251372	Plans: Protector's Silvered Chain Shirt	3	30	B	110
4	251377	Plans: Protector's Silvered Chain Leggings	3	30	B	125
5	251420	Plans: Warder's Gauntlet	3	60	B	175
5	251430	Plans: Warder's Pauldrons	3	60	B	210
6	251435	Plans: Warder's Wristguard	3	90	B	225
6	251415	Plans: Warder's Sabatons	3	90	B	240
6	251425	Plans: Warder's Waistguard	3	90	B	250
4	251369	Plans: Crusader's Chain Belt	3	30	B	45
4	251364	Plans: Crusader's Gloves	3	30	B	80
4	251359	Plans: Crusader's Boots	3	30	B	85
4	251384	Plans: Crusader's Silvered Chain Helm	3	30	B	95
4	251374	Plans: Crusader's Silvered Chain Shirt	3	30	B	110
4	251379	Plans: Crusader's Silvered Chain Leggings	3	30	B	125
5	251422	Plans: Justicar's Gauntlet	3	60	B	175
5	251432	Plans: Justicar's Pauldrons	3	60	B	210
6	251437	Plans: Justicar's Wristguards	3	90	B	225
6	251417	Plans: Justicar's Sabatons	3	90	B	240
6	251427	Plans: Justicar's Waistguard	3	90	B	250
6	251466	Plans: Thorium Cestus	3	90	B	250
6	251471	Plans: Legionite Glaive	3	120	B	300
6	251447	Plans: Enriched Thorium Breastplate	3	120	B	300
6	251449	Plans: Enriched Thorium Helm	3	120	B	300
6	251448	Plans: Enriched Thorium Leggings	3	120	B	300
6	251465	Plans: Thorium Greatmace	3	90	B	250
4	252765	Pattern: Brawler's Leather Belt	3	30	L	60
4	252777	Pattern: Brawler's Leather Gloves	3	30	L	75
4	252786	Pattern: Brawler's Leather Boots	3	30	L	85
4	252798	Pattern: Brawler's Leather Hood	3	30	L	100
4	252805	Pattern: Brawler's Leather Tunic	3	30	L	110
4	252820	Pattern: Brawler's Leather Legguards	3	30	L	125
4	252767	Pattern: Defender's Leather Belt	3	30	L	60
4	252779	Pattern: Defender's Leather Gloves	3	30	L	75
4	252788	Pattern: Defender's Leather Boots	3	30	L	85
4	252800	Pattern: Defender's Leather Hood	3	30	L	100
4	252807	Pattern: Defender's Leather Tunic	3	30	L	110
4	252822	Pattern: Defender's Leather Kilt	3	30	L	125
4	252766	Pattern: Trapper's Leather Belt	3	30	L	60
4	252778	Pattern: Trapper's Leather Gloves	3	30	L	75
4	252787	Pattern: Trapper's Leather Boots	3	30	L	85
4	252799	Pattern: Trapper's Leather Hood	3	30	L	100
4	252806	Pattern: Trapper's Leather Tunic	3	30	L	110
4	252821	Pattern: Trapper's Leather Legguards	3	30	L	125
4	252768	Pattern: Totemic Leather Belt	3	30	L	60
4	252780	Pattern: Totemic Leather Gloves	3	30	L	75
4	252789	Pattern: Totemic Leather Boots	3	30	L	85
4	252801	Pattern: Totemic Leather Hood	3	30	L	100
4	252808	Pattern: Totemic Leather Tunic	3	30	L	110
4	252823	Pattern: Totemic Leather Leggings	3	30	L	125
4	252769	Pattern: Stormrider's Leather Belt	3	30	L	60
4	252781	Pattern: Stormrider's Leather Gloves	3	30	L	75
4	252790	Pattern: Stormrider's Leather Boots	3	30	L	85
4	252802	Pattern: Stormrider's Leather Hood	3	30	L	100
4	252809	Pattern: Stormrider's Leather Tunic	3	30	L	110
4	252824	Pattern: Stormrider's Leather Kilt	3	30	L	125
4	252770	Pattern: Wisdom's Leather Belt	3	30	L	60
4	252782	Pattern: Wisdom's Leather Gloves	3	30	L	75
4	252791	Pattern: Wisdom's Leather Boots	3	30	L	85
4	252803	Pattern: Wisdom's Leather Hood	3	30	L	100
4	252810	Pattern: Wisdom's Leather Tunic	3	30	L	110
4	252825	Pattern: Wisdom's Leather Leggings	3	30	L	125
5	252836	Pattern: Prowler's Leather Gloves	3	60	L	175
5	252848	Pattern: Prowler's Leather Shoulders	3	60	L	210
6	252853	Pattern: Prowler's Leather Bracers	3	90	L	225
6	252860	Pattern: Prowler's Leather Boots	3	90	L	235
6	252872	Pattern: Prowler's Leather Waistguard	3	90	L	250
5	252837	Pattern: Skulker's Leather Gloves	3	60	L	175
5	252849	Pattern: Skulker's Leather Shoulder	3	60	L	210
6	252854	Pattern: Skulker's Leather Bracers	3	90	L	225
6	252861	Pattern: Skulker's Leather Boots	3	90	L	235
6	252873	Pattern: Skulker's Leather Waistguard	3	90	L	250
5	252839	Pattern: Warden's Leather Gloves	3	60	L	175
5	252850	Pattern: Warden's Leather Shoulders	3	60	L	210
6	252855	Pattern: Warden's Leather Bracers	3	90	L	225
6	252862	Pattern: Warden's Leather Boots	3	90	L	235
6	252874	Pattern: Warden's Leather Waistguard	3	90	L	250
5	252838	Pattern: Stalker's Leather Gloves	3	60	L	175
5	252900	Pattern: Stalker's Mail Shoulders	3	60	L	210
6	252904	Pattern: Stalker's Mail Bracers	3	90	L	225
6	252910	Pattern: Stalker's Mail Sabatons	3	90	L	235
6	252922	Pattern: Stalker's Mail Belt	3	90	L	250
5	252840	Pattern: Skirmisher's Leather Gloves	3	60	L	175
5	252902	Pattern: Skirmisher's Mail Shoulders	3	60	L	210
6	252906	Pattern: Skirmisher's Mail Bracers	3	90	L	225
6	252912	Pattern: Skirmisher's Mail Sabatons	3	90	L	235
6	252924	Pattern: Skirmisher's Mail Belt	3	90	L	250
5	252841	Pattern: Skycaller's Leather Gloves	3	60	L	175
5	252851	Pattern: Skycaller's Leather Shoulders	3	60	L	210
5	252901	Pattern: Skycaller's Mail Shoulders	3	60	L	210
6	252856	Pattern: Skycaller's Leather Bracers	3	90	L	225
6	252905	Pattern: Skycaller's Mail Bracers	3	90	L	225
6	252863	Pattern: Skycaller's Leather Boots	3	90	L	235
6	252911	Pattern: Skycaller's Mail Sabatons	3	90	L	235
6	252875	Pattern: Skycaller's Leather Waistguard	3	90	L	250
6	252923	Pattern: Skycaller's Mail Belt	3	90	L	250
5	252842	Pattern: Mender's Leather Gloves	3	60	L	175
5	252852	Pattern: Mender's Leather Shoulders	3	60	L	210
5	252903	Pattern: Mender's Mail Shoulders	3	60	L	210
6	252857	Pattern: Mender's Leather Bracers	3	90	L	225
6	252907	Pattern: Mender's Mail Bracers	3	90	L	225
6	252864	Pattern: Mender's Leather Boots	3	90	L	235
6	252913	Pattern: Mender's Mail Sabatons	3	90	L	235
6	252876	Pattern: Mender's Leather Waistguard	3	90	L	250
6	252925	Pattern: Mender's Mail Belt	3	90	L	250
4	253894	Pattern: Flame Boots	3	30	T	60
4	253918	Pattern: Flame Gloves	3	30	T	75
4	253930	Pattern: Flame Sash	3	30	T	85
4	253954	Pattern: Flame Circlet	3	30	T	100
4	253966	Pattern: Flame Gown	3	30	T	110
4	253992	Pattern: Flame Leggings	3	30	T	125
5	254026	Pattern: Fiery Handwraps	3	60	T	165
5	254054	Pattern: Netherflame Shoulders	3	60	T	195
5	254066	Pattern: Netherflame Cuffs	3	60	T	205
5	254086	Pattern: Fiery Waistcord	3	60	T	215
6	254112	Pattern: Fiery Sandals	3	90	T	235
4	253892	Pattern: Silky Boots	3	30	T	60
4	253916	Pattern: Silky Gloves	3	30	T	75
4	253928	Pattern: Silky Sash	3	30	T	85
4	253952	Pattern: Silky Circlet	3	30	T	100
4	253964	Pattern: Silky Gown	3	30	T	110
4	253990	Pattern: Silky Leggings	3	30	T	125
5	254024	Pattern: Frothing Handwraps	3	60	T	165
5	254052	Pattern: Netherfroth Shoulders	3	60	T	195
5	254064	Pattern: Netherfroth Cuffs	3	60	T	205
5	254084	Pattern: Frothing Waistcord	3	60	T	215
6	254110	Pattern: Frothing Sandals	3	90	T	235
4	253898	Pattern: Pearly Boots	3	30	T	60
4	253922	Pattern: Pearly Gloves	3	30	T	75
4	253934	Pattern: Pearly Sash	3	30	T	85
4	253958	Pattern: Pearly Circlet	3	30	T	100
4	253970	Pattern: Pearly Gown	3	30	T	110
4	253996	Pattern: Pearly Leggings	3	30	T	125
5	254030	Pattern: Golden Handwraps	3	60	T	165
5	254058	Pattern: Nethershine Shoulders	3	60	T	195
5	254070	Pattern: Nethershine Cuffs	3	60	T	205
5	254090	Pattern: Golden Waistcord	3	60	T	215
6	254116	Pattern: Golden Sandals	3	90	T	235
4	253896	Pattern: Shadow Boots	3	30	T	60
4	253920	Pattern: Shadow Gloves	3	30	T	75
4	253932	Pattern: Shadow Sash	3	30	T	85
4	253956	Pattern: Shadow Circlet	3	30	T	100
4	253968	Pattern: Shadow Gown	3	30	T	110
4	253994	Pattern: Shadow Leggings	3	30	T	125
5	254028	Pattern: Black Handwraps	3	60	T	165
5	254056	Pattern: Netherpearl Shoulders	3	60	T	195
5	254068	Pattern: Netherpearl Cuffs	3	60	T	205
5	254088	Pattern: Black Waistcord	3	60	T	215
6	254114	Pattern: Black Sandals	3	90	T	235
4	253900	Pattern: Shining Boots	3	30	T	60
4	253924	Pattern: Shining Gloves	3	30	T	75
4	253936	Pattern: Shining Sash	3	30	T	85
4	253960	Pattern: Shining Circlet	3	30	T	100
4	253972	Pattern: Shining Gown	3	30	T	110
4	253998	Pattern: Shining Leggings	3	30	T	125
5	254032	Pattern: Radiant Handwraps	3	60	T	165
5	254060	Pattern: Netherlight Shoulders	3	60	T	195
5	254072	Pattern: Netherlight Cuffs	3	60	T	205
5	254092	Pattern: Radiant Waistcord	3	60	T	215
6	254118	Pattern: Radiant Sandals	3	90	T	235
4	253890	Pattern: Pristine Boots	3	30	T	60
4	253914	Pattern: Pristine Gloves	3	30	T	75
4	253926	Pattern: Pristine Sash	3	30	T	85
4	253950	Pattern: Pristine Circlet	3	30	T	100
4	253962	Pattern: Pristine Gown	3	30	T	110
4	253988	Pattern: Pristine Leggings	3	30	T	125
5	254050	Pattern: Nethergeld Shoulders	3	60	T	195
5	254062	Pattern: Nethergeld Cuffs	3	60	T	205
5	254082	Pattern: Gilded Waistcord	3	60	T	215
6	254108	Pattern: Gilded Sandals	3	90	T	235
]]

-- Other Merchant's Favor goods: standing, item id, name, quality, cost text, profession.
local OTHER={
    {5,262902,"Forged Delivery Receipt",1,"15 Merchant's Favor"},
    {6,262896,"Forger's Quill",1,"15 Merchant's Favor"},
    {6,262766,"Reins of the Pack Kodo",4,"6,000 Merchant's Favor · level 60, Journeyman Riding"},
    {4,271621,"Alchemy Certification",2,"1,000 Merchant's Favor · skill 300 (title)","Alchemy"},
    {4,271622,"Blacksmithing Certification",2,"1,000 Merchant's Favor · skill 300 (title)","Blacksmithing"},
    {4,271624,"Enchanting Certification",2,"1,000 Merchant's Favor · skill 300 (title)","Enchanting"},
    {4,271625,"Engineering Certification",2,"1,000 Merchant's Favor · skill 300 (title)","Engineering"},
    {4,271626,"Leatherworking Certification",2,"1,000 Merchant's Favor · skill 300 (title)","Leatherworking"},
    {4,271627,"Tailoring Certification",2,"1,000 Merchant's Favor · skill 300 (title)","Tailoring"},
}

local function AddTo(faction)
    if not faction or faction.recipesAdded then return end
    faction.recipesAdded=true
    faction.rewards=faction.rewards or {}
    faction.hasProfessions=true
    local seen={}
    for _,items in pairs(faction.rewards) do for _,item in ipairs(items) do seen[item.id]=true end end
    local function Add(reaction,item)
        if seen[item.id] then return end
        seen[item.id]=true
        faction.rewards[reaction]=faction.rewards[reaction] or {}
        table.insert(faction.rewards[reaction],item)
    end
    for _,row in ipairs(OTHER) do
        Add(row[1],{id=row[2],name=row[3],quality=row[4],cost=row[5],prof=row[6]})
    end
    for line in RECIPES:gmatch("[^\n]+") do
        local reaction,id,name,quality,favor,prof,skill=line:match("^(%d)\t(%d+)\t(.-)\t(%d)\t(%d+)\t(%a)\t(%d+)$")
        if reaction then
            Add(tonumber(reaction),{id=tonumber(id),name=name,quality=tonumber(quality),cost=favor.." Merchant's Favor · skill "..skill,
                prof=PROFESSIONS[prof],skill=tonumber(skill)})
        end
    end
    -- Inside each standing: cheapest skill first, grouped by profession.
    for _,items in pairs(faction.rewards) do
        table.sort(items,function(a,b)
            if (a.prof or "")~=(b.prof or "") then return (a.prof or "")<(b.prof or "") end
            if (a.skill or 0)~=(b.skill or 0) then return (a.skill or 0)<(b.skill or 0) end
            return a.name<b.name
        end)
    end
end

for _,faction in ipairs(A.factions or {}) do
    if faction.id==2587 or faction.id==2586 then AddTo(faction) end
end
