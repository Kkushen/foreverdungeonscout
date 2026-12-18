local _, A = ...
-- Interface strings. Keys are the English text; a missing translation falls back
-- to English. Quest, item, boss and zone names come from the game client instead.
local L=setmetatable({},{__index=function(_,key) return key end})
A.L=L
local clientLocale
function A.ClientLocale()
    if clientLocale then return clientLocale end -- fixed for the session; asked thousands of times per search
    local locale=GetLocale and GetLocale() or "enUS"
    if locale=="enGB" then locale="enUS" end
    if locale=="esMX" then locale="esES" end -- one Spanish table for both clients
    if locale=="ptPT" then locale="ptBR" end
    clientLocale=locale
    return locale
end
-- Lower-case text, remembered: search compares every name in the guide on each keystroke.
A.Lower=setmetatable({},{__index=function(cache,text)
    local lower=text:lower()
    rawset(cache,text,lower)
    return lower
end})
-- Languages that need another client's fonts can never be chosen here: free their tables.
function A.DropUnusableLocales()
    local client=A.ClientLocale()
    for _,entry in ipairs(A.LANGUAGES) do
        if entry[3] and entry[1]~=client then A.locales[entry[1]]=nil end
    end
end
A.locales={}
-- Languages in the options, by their own names. Russian, Korean and Chinese need the fonts
-- of their own game client, so they are offered only there ("Auto" picks them there too).
A.LANGUAGES={
    {"enUS","English"},{"deDE","Deutsch"},{"frFR","Français"},{"esES","Español"},{"itIT","Italiano"},
    {"ptBR","Português (Brasil)"},{"ruRU","Русский",true},{"koKR","한국어",true},{"zhCN","简体中文",true},{"zhTW","繁體中文",true},
}
function A.LanguageChoices()
    local list={{"auto",L["Auto"]}}
    local client=A.ClientLocale()
    for _,entry in ipairs(A.LANGUAGES) do
        if not entry[3] or entry[1]==client then list[#list+1]={entry[1],entry[2]} end
    end
    return list
end
-- Language actually shown: the saved choice, or the client language when we have it.
function A.UILanguage()
    local choice=A.db and A.db.language or "auto"
    -- A saved choice that needs another client's fonts falls back to Auto.
    for _,entry in ipairs(A.LANGUAGES) do
        if entry[1]==choice and entry[3] and choice~=A.ClientLocale() then choice="auto" end
    end
    if choice=="auto" then
        local client=A.ClientLocale()
        return A.locales[client] and client or "enUS"
    end
    return choice
end
-- Client-provided names are used only when they are in the chosen language.
function A.UseClientNames()
    local choice=A.db and A.db.language or "auto"
    return choice=="auto" or choice==A.ClientLocale()
end
function A.ApplyLanguage()
    for key in pairs(L) do rawset(L,key,nil) end
    for key,value in pairs(A.locales[A.UILanguage()] or {}) do rawset(L,key,value) end
end
-- Quest states are kept in English internally; this turns them into display text.
function A.StatusText(status,compact)
    if not status then return "" end
    local step=status:match("^Prereq: (.+)$")
    if step then return compact and L["Pre-quest"] or (L["Prereq"]..": "..L[step]) end
    local level=status:match("^Level (%d+)$")
    if level then return L["Level %s"]:format(level) end
    -- "Rep 4": the giver needs that standing (A.RepNeeded), shown as "Needs Neutral".
    local rep=status:match("^Rep (%d+)$")
    if rep then return L["Needs %s"]:format(A.StandingLabel and A.StandingLabel(tonumber(rep)) or rep) end
    if compact then
        if status=="Follow-up in log" then return L["In log"] end
        if status=="Follow-up needed" then return L["Follow-up"] end
    end
    return L[status]
end
A.locales.deDE={
    ["Elite Zones"]="Elitegebiete",
    ["No elite zones for this faction or level."]="Keine Elitegebiete für Fraktion oder Stufe.",
    
    -- Compact quest view
    ["Step %d/%d: "]="Schritt %d/%d: ",
    ["Follow-up: "]="Folgequest: ",
    ["Next"]="Nächster",
    ["All steps (%d)"]="Alle Schritte (%d)",
    ["Click to close"]="Klicken zum Schließen",
    ["Click for the next step"]="Klicken für den nächsten Schritt",
    -- Level ranges
    ["Recommended %d–%d"]="Empfohlen %d–%d",
    ["Group Finder %d–%d"]="Gruppensuche %d–%d",
    ["Recommended level ranges"]="Empfohlene Stufenbereiche",
    ["Shows dungeons whose range includes your level: 4 below to 2 above the last boss; whole-dungeon spans for wing dungeons. Quest faction requirements are separate."]="Zeigt Dungeons, deren Bereich deine Stufe enthält: 4 unter bis 2 über dem letzten Boss; bei Flügel-Dungeons der ganze Dungeon. Quest-Fraktionen gelten separat.",
    -- Style: keep labels about as long as the English ones so nothing overflows.
    -- WoW terms German players use anyway stay English: Dungeon, Loot, Raid, Quest,
    -- Boss, Drop, Item, Rare, Tracker, Guide.
    -- Quest states
    ["Pick up"]="Annehmen", ["In log"]="Im Log", ["Turn in"]="Abgeben", ["Complete"]="Fertig",
    ["Guide step"]="Hinweis", ["Done"]="Fertig", ["Loot here"]="Hier looten", ["Follow-up"]="Folgequest",
    ["Accept inside"]="Drinnen annehmen", ["Loot inside"]="Drinnen looten",
    ["Follow-up in log"]="Folgequest im Log", ["Follow-up needed"]="Folgequest offen",
    ["Pre-quest"]="Vorquest", ["Prereq"]="Vorquest", ["Needs %s"]="Braucht %s", ["Level %s"]="Stufe %s", ["lv. %s"]="St. %s",
    ["Easy"]="Leicht", ["Medium"]="Mittel", ["Hard"]="Schwer", ["Effort: "]="Aufwand: ",
    -- Main window
    ["Options"]="Optionen", ["Prep"]="Vorb.", ["Map"]="Karte",
    ["For you"]="Für dich", ["All"]="Alle", 
    ["Quest XP: "]="Quest-EP: ", ["Quest XP: —"]="Quest-EP: —",
    ["Mark dungeon complete"]="Dungeon abgeschlossen",
    ["No dungeons in your level range."]="Keine Dungeons für deine Stufe.",
    ["Show dungeon entrance on map"]="Dungeoneingang auf Karte zeigen", ["%s entrance"]="Eingang %s",
    ["Drag to resize the upper and lower panels"]="Ziehen ändert die Aufteilung oben/unten",
    ["Right-click to restore the default split."]="Rechtsklick setzt sie zurück.",
    ["Pop-up when a rare shows up inside a dungeon."]="Hinweis, wenn in einem Dungeon ein Rare auftaucht.",
    ["Nameplate skull"]="Totenkopf über Plakette",
    ["A macro with /targetexact for the current dungeon's rares, refreshed whenever you enter a dungeon. Press it yourself while you run: the game does not let addons target for you."]="Ein Makro mit /targetexact für die Rares des aktuellen Dungeons, aktualisiert bei jedem Dungeonbetreten. Selbst drücken: Addons dürfen nicht für dich anwählen.",
    ["Macro \"FDS Rares\" ready. Put it on a bar and press it while you run: it targets this dungeon's rares when they are around, and updates itself in every dungeon."]="Makro „FDS Rares“ bereit. Auf eine Leiste legen und unterwegs drücken: Es wählt die Rares dieses Dungeons an, wenn sie in der Nähe sind, und aktualisiert sich in jedem Dungeon.",
    ["Rare spotted"]="Rare entdeckt",
    ["Rare spotter"]="Rare-Spotter",
    ["Alerts"]="Hinweise",
    ["Sound"]="Ton",
    
    ["Rare spotted: %s"]="Rare entdeckt: %s",
    ["Unknown rare"]="Unbekanntes Rare",
    
    
    -- Quests
    ["Lv. "]="St. ", ["Share"]="Teilbar", ["Pre"]="Vor",
    ["Starts"]="Start", 
    ["Pin unavailable"]="Kein Pin", ["Show entrance"]="Eingang zeigen", ["Show drop on map"]="Drop auf Karte",
    ["Show giver on map"]="Questgeber zeigen", ["Show on map"]="Auf Karte",
    ["Rewards"]="Belohnung",
    ["Follow-up "]="Folgequest ",
    ["No Horde quest listed. Clear Deadmines for the Novice Spelunker challenge."]="Keine Horde-Quest. Die Deadmines zählen für die Novice-Spelunker-Herausforderung.",
    -- Preparation
    ["Your quest progress"]="Dein Questfortschritt", ["Quest items to watch"]="Wichtige Questitems",
    ["Important preparation"]="Wichtige Vorbereitung",
    
    ["Ready to turn in"]="Zum Abgeben", ["In your quest log"]="Im Questlog", ["Still to pick up"]="Noch annehmen",
    ["All quests for this dungeon are turned in."]="Alle Quests dieses Dungeons sind abgegeben.",
    ["No quests for your character here."]="Keine Quests für deinen Charakter.", ["Turned in: %d"]="Abgegeben: %d",
    ["Dungeon preparation"]="Dungeon-Vorbereitung", ["No tracked quest steps"]="Keine Questschritte",
    ["One step for each main quest accepted and each prerequisite completed. Shared steps count once. Follow-ups do not increase the total."]="Ein Schritt je angenommener Hauptquest und je erledigter Vorquest. Gleiche Schritte zählen einmal; Folgequests zählen nicht mit.",
    ["Red: preparing or unfinished dungeon objectives. Yellow: objectives finished; turn-ins or follow-ups remain. Green: all turned in, including follow-ups for this dungeon."]="Rot: Vorbereitung oder Dungeonziele offen. Gelb: Ziele erledigt, Abgaben oder Folgequests offen. Grün: alles abgegeben, auch die Folgequests.",
    -- Loot
    ["All encounters"]="Alle Bosse", ["Boss unknown"]="Boss unbekannt", ["All loot"]="Aller Loot", ["Weapons"]="Waffen",
    ["Armor, cloaks, shields and off-hands"]="Rüstung, Umhänge, Schilde, Nebenhand",
    ["Rings, trinkets and necklaces"]="Ringe, Schmuck und Halsketten",
    ["Boss information is not available yet."]="Noch keine Boss-Infos.",
    ["Class"]="Klasse", ["%s only"]="Nur %s", ["Equipment for your class"]="Ausrüstung für deine Klasse",
    ["Includes armor and weapons your class can train to use. Does not rank upgrades or filter by your current level. Items with unknown equipment types are hidden."]="Rüstung und Waffen, die deine Klasse lernen kann. Keine Bewertung von Upgrades, kein Filter nach Stufe. Items mit unbekanntem Typ werden ausgeblendet.",
    ["No items match these filters."]="Keine Items für diese Filter.", ["No equipment listed."]="Keine Ausrüstung.",
    ["%d drops with the current filters"]="%d Drops mit diesen Filtern",
    ["Choice reward"]="Wahlbelohnung", ["Rare spawn"]="Rare", ["Encounter: "]="Boss: ",
    ["Head"]="Kopf", ["Shoulder"]="Schulter", ["Chest"]="Brust", ["Wrist"]="Arme", ["Hands"]="Hände",
    ["Waist"]="Taille", ["Legs"]="Beine", ["Feet"]="Füße", ["Back"]="Rücken", ["Neck"]="Hals",
    ["Trinket"]="Schmuck", ["Shield"]="Schild", ["Ranged"]="Distanz", ["Cloth"]="Stoff", ["Leather"]="Leder",
    ["Mail"]="Kette", ["Plate"]="Platte", ["Sword"]="Schwert", ["Axe"]="Axt", ["Mace"]="Kolben",
    ["Dagger"]="Dolch", ["Staff"]="Stab", ["Polearm"]="Stange", ["Wand"]="Wand", ["Bow"]="Bogen",
    ["Gun"]="Gewehr", ["Crossbow"]="Armbrust", ["Thrown"]="Wurfw.", ["Fist"]="Faust", ["Relic"]="Relikt",
    -- Maps
    ["A dungeon layout is not available for this instance yet."]="Für diesen Dungeon gibt es noch keine Karte.",
    ["Dungeon Scout location"]="Dungeon-Scout-Ort", 
    ["Set a map pin for %s."]="Pin für %s gesetzt.",
    ["Map pin set for %s. Open your map (M) to see it."]="Kartenpin für %s gesetzt. Öffne deine Karte (M).",
    ["Show elite area on map"]="Elitegebiet auf der Karte zeigen",
    ["This client cannot link map pins in chat."]="Dieser Client kann keine Kartenpins im Chat verlinken.",
    ["Elite area"]="Elitegebiet",
    ["Encounter %d"]="Boss %d",
    ["Click for loot and notes."]="Klicken für Beute und Hinweise.",
    ["Auto-open: on"]="Auto-Öffnen: an",
    ["Auto-open: off"]="Auto-Öffnen: aus",
    ["World map"]="Weltkarte",
    ["Open this map when you open the world map inside the dungeon."]="Diese Karte öffnen, wenn du im Dungeon die Weltkarte öffnest.",
    ["Set a map pin for %s; the map opens after combat."]="Pin für %s gesetzt; die Karte öffnet sich nach dem Kampf.",
    ["The map for %s opens after combat."]="Die Karte für %s öffnet sich nach dem Kampf.",
    ["Showing an approximate map marker for %s; this client did not accept a native pin."]="Ungefähre Markierung für %s; der Client hat keinen Pin angenommen.",
    -- Tracker
    ["Next"]="Danach", ["Hide tracker"]="Tracker aus", ["No unfinished quests for this dungeon."]="Keine offenen Quests für diesen Dungeon.",
    ["Left-click: open in guide · Right-click: map pin"]="Linksklick: im Guide öffnen · Rechtsklick: Pin",
    -- Route
    ["Leveling route"]="Levelroute", ["Level"]="Stufe", ["You are here"]="Du bist hier",
    ["Optional step"]="Optional", ["Mark step done"]="Erledigt",
    ["This route is written for the Horde. An Alliance route will follow."]="Diese Route ist für die Horde. Eine Allianz-Route folgt.",
    ["Dungeons on this step"]="Dungeons hier", 
    -- Options
    ["Classic"]="Klassisch", ["Dark"]="Dunkel",
    ["Language"]="Sprache", ["Auto"]="Auto", ["Reload now"]="Neu laden",
    ["Reload the interface to switch the language."]="Neu laden, um die Sprache zu wechseln.",
    ["Auto follows your game client. Quest, item, boss and zone names come from the game itself whenever it knows them."]="Auto folgt deinem Spielclient. Quest-, Item-, Boss- und Gebietsnamen kommen direkt aus dem Spiel, sobald es sie kennt.",
    ["Minimap button"]="Minikarte", ["Button"]="Symbol", ["Show"]="An", ["Hide"]="Aus", ["On hover"]="Bei Maus",
    ["Quest tracker"]="Quest-Tracker", ["Background"]="Hintergrund", ["On"]="An", ["Off"]="Aus",
    ["Movable"]="Frei", ["Locked"]="Fixiert", ["Reset"]="Reset",
    ["Key bindings"]="Tasten",
    ["Controller"]="Controller", ["Navigation"]="Navigation",
    ["Uses WoW's own gamepad mode. D-pad moves, A selects, B goes back, LB/RB switch tabs, LT/RT switch dungeons, X pins, Y changes page."]="Nutzt den Gamepad-Modus von WoW. Steuerkreuz bewegt, A wählt, B zurück, LB/RB wechseln Tabs, LT/RT Dungeons, X pinnt, Y wechselt die Seite.",
    ["Click, then press a key or controller button. Right-click (X) clears; Escape (B) cancels."]="Klicke, dann Taste oder Controller-Knopf drücken. Rechtsklick (X) löscht, Escape (B) bricht ab.",
    ["Tracker nav"]="Tracker-Nav", ["Tracker navigation: A opens in the guide, X sets the map pin, Y collapses, B exits."]="Tracker-Navigation: A öffnet im Guide, X setzt den Map-Pin, Y klappt ein, B beendet.",
    -- Raids
    ["%d players"]="%d Spieler",
    
    ["Encounters (%d)"]="Bosse (%d)",
    ["Extended"]="Verlängert",
    ["Guide"]="Guide",
    ["Legacy challenge"]="Legacy-Erfolg",
    ["Lockouts for this character and your other characters."]="Raid-IDs dieses Charakters und deiner anderen Charaktere.",
    
    
    
    
    
    
    
    ["Skull: defeated this ID · Check: defeated before"]="Totenkopf: diese ID besiegt · Haken: früher besiegt",
    ["Unlocks %s"]="Öffnet am %s",
    ["Your IDs"]="Deine IDs",
    ["Your raid IDs"]="Deine Raid-IDs",
    ["Create macros"]="Makros erstellen", ["Leave combat to create macros."]="Makros erst nach dem Kampf.", ["No free account macro slot. Free one in Game Menu › Macros and try again."]="Kein freier Account-Makroplatz. Mach einen in Spielmenü › Makros frei.", ["Macros ready: FDS Guide (/fds) and FDS Tracker (/fds nav). Place them on a controller action bar from Game Menu › Macros."]="Makros bereit: FDS Guide (/fds) und FDS Tracker (/fds nav). Leg sie über Spielmenü › Makros auf eine Controller-Leiste.", ["FDS Guide opens the guide, FDS Tracker navigates the tracker. Put them on a controller action bar."]="FDS Guide öffnet den Guide, FDS Tracker navigiert den Tracker. Auf eine Controller-Leiste legen.",
    ["Leave combat to navigate the tracker."]="Tracker-Navigation erst nach dem Kampf.",
    ["None"]="Keine", ["Change keybindings after combat."]="Tasten erst nach dem Kampf ändern.",
    ["Press key (Esc cancels)"]="Taste drücken (Esc)", ["That key could not be assigned."]="Taste nicht belegbar.",
    ["Left-click to assign; right-click to clear."]="Linksklick belegt, Rechtsklick löscht.",
    ["Also available in WoW Key Bindings under Forever Dungeon Scout."]="Auch in den WoW-Tastenbelegungen unter Forever Dungeon Scout.",
    ["Left-click: guide | Right-click: tracker"]="Linksklick: Guide | Rechtsklick: Tracker",
    ["Drag to move the minimap button."]="Ziehen verschiebt das Symbol.",
    ["loaded. Type /fds to open."]="geladen. Öffnen mit /fds.",
}
A.locales.frFR={
    ["Elite Zones"]="Zones élites",
    ["No elite zones for this faction or level."]="Aucune zone élite pour cette faction ou ce niveau.",
    
    -- Compact quest view
    ["Step %d/%d: "]="Étape %d/%d : ",
    ["Follow-up: "]="Suite : ",
    ["Next"]="Suivant",
    ["All steps (%d)"]="Toutes les étapes (%d)",
    ["Click to close"]="Cliquer pour fermer",
    ["Click for the next step"]="Cliquer pour l'étape suivante",
    -- Level ranges
    ["Recommended %d–%d"]="Conseillé %d–%d",
    ["Group Finder %d–%d"]="Recherche %d–%d",
    ["Recommended level ranges"]="Niveaux conseillés",
    ["Shows dungeons whose range includes your level: 4 below to 2 above the last boss; whole-dungeon spans for wing dungeons. Quest faction requirements are separate."]="Affiche les dungeons dont la plage inclut ton niveau : 4 sous à 2 au-dessus du dernier boss ; tout le dungeon pour ceux à ailes. Les factions de quête sont à part.",
    -- Same length rule as German; WoW terms stay English (Dungeon, Loot, Raid, Boss, Drop, Item, Rare, Tracker, Guide).
    ["Pick up"]="Prendre",
    ["In log"]="Journal",
    ["Turn in"]="Rendre",
    ["Complete"]="Fini",
    ["Guide step"]="Conseil",
    ["Done"]="Fini",
    ["Loot here"]="Loot ici",
    ["Accept inside"]="Prendre dedans",
    ["Loot inside"]="Loot dedans",
    ["Follow-up"]="Suite",
    ["Follow-up in log"]="Suite au journal",
    ["Follow-up needed"]="Suite à faire",
    ["Pre-quest"]="Pré-quête",
    ["Prereq"]="Préreq",
    ["Level %s"]="Niveau %s",
    ["lv. %s"]="niv. %s",
    ["Easy"]="Facile",
    ["Medium"]="Moyen",
    ["Hard"]="Dur",
    ["Effort: "]="Effort : ",
    ["Options"]="Options",
    ["Prep"]="Prép.",
    ["Map"]="Carte",
    ["For you"]="Pour toi",
    ["All"]="Tous",
    ["Quest XP: "]="XP quêtes : ",
    ["Quest XP: —"]="XP quêtes : —",
    ["Mark dungeon complete"]="Dungeon terminé",
    ["No dungeons in your level range."]="Aucun dungeon pour ton niveau.",
    ["Show dungeon entrance on map"]="Entrée du dungeon sur la carte",
    ["%s entrance"]="Entrée %s",
    ["Drag to resize the upper and lower panels"]="Glisser pour régler haut et bas",
    ["Right-click to restore the default split."]="Clic droit pour réinitialiser.",
    ["Pop-up when a rare shows up inside a dungeon."]="Alerte quand un rare apparaît dans un donjon.",
    ["Nameplate skull"]="Crâne sur la barre de nom",
    ["A macro with /targetexact for the current dungeon's rares, refreshed whenever you enter a dungeon. Press it yourself while you run: the game does not let addons target for you."]="Une macro /targetexact pour les rares du donjon actuel, mise à jour à chaque entrée en donjon. Appuyez vous-même : le jeu interdit aux addons de cibler à votre place.",
    ["Macro \"FDS Rares\" ready. Put it on a bar and press it while you run: it targets this dungeon's rares when they are around, and updates itself in every dungeon."]="Macro « FDS Rares » prête. Placez-la sur une barre et appuyez en chemin : elle cible les rares du donjon s'ils sont là, et se met à jour dans chaque donjon.",
    ["Rare spotted"]="Rare repéré",
    ["Rare spotter"]="Repérage des rares",
    ["Alerts"]="Alertes",
    ["Sound"]="Son",
    
    ["Rare spotted: %s"]="Rare repéré : %s",
    ["Unknown rare"]="Rare inconnu",
    
    ["Lv. "]="Niv. ",
    ["Share"]="Partage",
    
    ["Pre"]="Pré",
    
    ["Starts"]="Début",
    ["Pin unavailable"]="Pas de pin",
    ["Show entrance"]="Voir l'entrée",
    ["Show drop on map"]="Drop sur carte",
    ["Show giver on map"]="Donneur sur carte",
    ["Show on map"]="Sur la carte",
    ["Rewards"]="Gains",
    ["Follow-up "]="Suite ",
    ["No Horde quest listed. Clear Deadmines for the Novice Spelunker challenge."]="Aucune quête Horde. Les Deadmines comptent pour le défi Novice Spelunker.",
    ["Your quest progress"]="Ta progression",
    ["Quest items to watch"]="Objets de quête",
    ["Important preparation"]="Préparation clé",
    
    ["Ready to turn in"]="À rendre",
    ["In your quest log"]="Au journal",
    ["Still to pick up"]="À prendre",
    ["All quests for this dungeon are turned in."]="Toutes les quêtes de ce dungeon sont rendues.",
    ["No quests for your character here."]="Aucune quête pour ton personnage.",
    ["Turned in: %d"]="Rendues : %d",
    ["Dungeon preparation"]="Préparation dungeon",
    ["No tracked quest steps"]="Aucune étape suivie",
    ["One step for each main quest accepted and each prerequisite completed. Shared steps count once. Follow-ups do not increase the total."]="Une étape par quête principale acceptée et par pré-quête terminée. Les étapes communes comptent une fois ; les suites ne comptent pas.",
    ["Red: preparing or unfinished dungeon objectives. Yellow: objectives finished; turn-ins or follow-ups remain. Green: all turned in, including follow-ups for this dungeon."]="Rouge : préparation ou objectifs en cours. Jaune : objectifs faits, rendus ou suites restants. Vert : tout est rendu, suites comprises.",
    ["All encounters"]="Tous les boss", ["Boss unknown"]="Boss inconnu",
    ["All loot"]="Tout loot",
    ["Weapons"]="Armes",
    ["Armor, cloaks, shields and off-hands"]="Armures, capes, boucliers, main gauche",
    ["Rings, trinkets and necklaces"]="Anneaux, bijoux et colliers",
    ["Boss information is not available yet."]="Pas encore d'infos sur les boss.",
    ["Class"]="Classe",
    ["%s only"]="%s seul.",
    ["Equipment for your class"]="Équipement de ta classe",
    ["Includes armor and weapons your class can train to use. Does not rank upgrades or filter by your current level. Items with unknown equipment types are hidden."]="Armures et armes que ta classe peut apprendre. Pas de classement ni de filtre par niveau. Les items de type inconnu sont masqués.",
    ["No items match these filters."]="Aucun item pour ces filtres.",
    ["No equipment listed."]="Aucun équipement.",
    
    
    ["%d drops with the current filters"]="%d drops avec ces filtres",
    ["Choice reward"]="Au choix",
    ["Rare spawn"]="Rare",
    ["Encounter: "]="Boss : ",
    ["Head"]="Tête",
    ["Shoulder"]="Épaules",
    ["Chest"]="Torse",
    ["Wrist"]="Poignet",
    ["Hands"]="Mains",
    ["Waist"]="Taille",
    ["Legs"]="Jambes",
    ["Feet"]="Pieds",
    ["Back"]="Dos",
    ["Neck"]="Cou",
    ["Trinket"]="Bijou",
    ["Shield"]="Bouclier",
    ["Ranged"]="Distance",
    ["Cloth"]="Tissu",
    ["Leather"]="Cuir",
    ["Mail"]="Maille",
    ["Plate"]="Plaques",
    ["Sword"]="Épée",
    ["Axe"]="Hache",
    ["Mace"]="Masse",
    ["Dagger"]="Dague",
    ["Staff"]="Bâton",
    ["Polearm"]="Hast",
    ["Wand"]="Wand",
    ["Bow"]="Arc",
    ["Gun"]="Fusil",
    ["Crossbow"]="Arbalète",
    ["Thrown"]="Jet",
    ["Fist"]="Poing",
    ["Relic"]="Relique",
    ["A dungeon layout is not available for this instance yet."]="Pas encore de carte pour ce dungeon.",
    ["Dungeon Scout location"]="Lieu Dungeon Scout",
    ["Set a map pin for %s."]="Pin placé pour %s.",
    ["Map pin set for %s. Open your map (M) to see it."]="Pin placé pour %s. Ouvre ta carte (M).",
    ["Show elite area on map"]="Afficher la zone d'élite sur la carte",
    ["This client cannot link map pins in chat."]="Ce client ne peut pas lier de pin dans le chat.",
    ["Elite area"]="Zone d'élite",
    ["Encounter %d"]="Boss %d",
    ["Click for loot and notes."]="Cliquer pour le butin et les notes.",
    ["Auto-open: on"]="Ouverture auto : oui",
    ["Auto-open: off"]="Ouverture auto : non",
    ["World map"]="Carte du monde",
    ["Open this map when you open the world map inside the dungeon."]="Ouvrir cette carte quand tu ouvres la carte du monde dans le donjon.",
    ["Set a map pin for %s; the map opens after combat."]="Pin placé pour %s ; la carte s'ouvre après le combat.",
    ["The map for %s opens after combat."]="La carte pour %s s'ouvre après le combat.",
    ["Showing an approximate map marker for %s; this client did not accept a native pin."]="Marqueur approximatif pour %s ; le client a refusé le pin.",
    ["Next"]="Puis",
    ["Hide tracker"]="Masquer",
    ["No unfinished quests for this dungeon."]="Aucune quête en cours pour ce dungeon.",
    ["Left-click: open in guide · Right-click: map pin"]="Clic gauche : ouvrir dans le guide · Clic droit : pin",
    ["Leveling route"]="Route de level",
    ["Level"]="Niveau",
    ["You are here"]="Tu es ici",
    ["Optional step"]="Optionnel",
    ["Mark step done"]="Fait",
    ["This route is written for the Horde. An Alliance route will follow."]="Cette route est pour la Horde. Une route Alliance suivra.",
    ["Dungeons on this step"]="Dungeons ici",
    
    ["Classic"]="Classique",
    ["Dark"]="Sombre",
    ["Language"]="Langue",
    ["Auto"]="Auto",
    ["Reload now"]="Recharger",
    ["Reload the interface to switch the language."]="Recharge l'interface pour changer de langue.",
    ["Auto follows your game client. Quest, item, boss and zone names come from the game itself whenever it knows them."]="Auto suit ton client de jeu. Les noms de quêtes, items, boss et zones viennent du jeu dès qu'il les connaît.",
    ["Minimap button"]="Minicarte",
    ["Button"]="Bouton",
    ["Show"]="Oui",
    ["Hide"]="Non",
    ["On hover"]="Survol",
    ["Quest tracker"]="Tracker",
    ["Background"]="Fond",
    ["On"]="Oui",
    ["Off"]="Non",
    ["Movable"]="Libre",
    ["Locked"]="Fixe",
    ["Reset"]="Reset",
    ["Key bindings"]="Touches",
    ["Controller"]="Manette", ["Navigation"]="Navigation",
    ["Uses WoW's own gamepad mode. D-pad moves, A selects, B goes back, LB/RB switch tabs, LT/RT switch dungeons, X pins, Y changes page."]="Utilise le mode manette de WoW. Croix : déplacer, A : choisir, B : retour, LB/RB : onglets, LT/RT : dungeons, X : pin, Y : page.",
    ["Click, then press a key or controller button. Right-click (X) clears; Escape (B) cancels."]="Clique puis appuie sur une touche ou un bouton de manette. Clic droit (X) efface ; Échap (B) annule.",
    ["Tracker nav"]="Nav tracker", ["Tracker navigation: A opens in the guide, X sets the map pin, Y collapses, B exits."]="Navigation tracker : A ouvre le guide, X pose le pin, Y replie, B quitte.",
    -- Raids
    ["%d players"]="%d joueurs",
    
    ["Encounters (%d)"]="Boss (%d)",
    ["Extended"]="Prolongé",
    ["Guide"]="Guide",
    ["Legacy challenge"]="Défi Legacy",
    ["Lockouts for this character and your other characters."]="ID de raid de ce personnage et de tes autres personnages.",
    
    
    
    
    
    
    
    ["Skull: defeated this ID · Check: defeated before"]="Crâne : vaincu cet ID · Coche : déjà vaincu",
    ["Unlocks %s"]="Ouvre le %s",
    ["Your IDs"]="Tes ID",
    ["Your raid IDs"]="Tes ID de raid",
    ["Create macros"]="Créer macros", ["Leave combat to create macros."]="Macros après le combat.", ["No free account macro slot. Free one in Game Menu › Macros and try again."]="Aucun emplacement de macro libre. Libère-en un dans Menu › Macros.", ["Macros ready: FDS Guide (/fds) and FDS Tracker (/fds nav). Place them on a controller action bar from Game Menu › Macros."]="Macros prêtes : FDS Guide (/fds) et FDS Tracker (/fds nav). Place-les sur une barre manette via Menu › Macros.", ["FDS Guide opens the guide, FDS Tracker navigates the tracker. Put them on a controller action bar."]="FDS Guide ouvre le guide, FDS Tracker navigue le tracker. À placer sur une barre manette.",
    ["Leave combat to navigate the tracker."]="Navigation du tracker après le combat.",
    ["None"]="Aucune",
    ["Change keybindings after combat."]="Change les touches après le combat.",
    ["Press key (Esc cancels)"]="Touche (Échap)",
    ["That key could not be assigned."]="Touche non attribuable.",
    ["Left-click to assign; right-click to clear."]="Clic gauche attribue, clic droit efface.",
    ["Also available in WoW Key Bindings under Forever Dungeon Scout."]="Aussi dans les raccourcis de WoW, sous Forever Dungeon Scout.",
    ["Left-click: guide | Right-click: tracker"]="Clic gauche : guide | Clic droit : tracker",
    ["Drag to move the minimap button."]="Glisser pour déplacer le bouton.",
    ["loaded. Type /fds to open."]="chargé. Tape /fds pour ouvrir.",
}
A.locales.esES={
    ["Elite Zones"]="Zonas élite",
    ["No elite zones for this faction or level."]="No hay zonas élite para esta facción o nivel.",
    
    -- Compact quest view
    ["Step %d/%d: "]="Paso %d/%d: ",
    ["Follow-up: "]="Continuación: ",
    ["Next"]="Siguiente",
    ["All steps (%d)"]="Todos los pasos (%d)",
    ["Click to close"]="Clic para cerrar",
    ["Click for the next step"]="Clic para el siguiente paso",
    -- Level ranges
    ["Recommended %d–%d"]="Recomendado %d–%d",
    ["Group Finder %d–%d"]="Buscador %d–%d",
    ["Recommended level ranges"]="Niveles recomendados",
    ["Shows dungeons whose range includes your level: 4 below to 2 above the last boss; whole-dungeon spans for wing dungeons. Quest faction requirements are separate."]="Muestra dungeons cuyo rango incluye tu nivel: 4 por debajo a 2 por encima del último boss; todo el dungeon si tiene alas. Las facciones de quest van aparte.",
    -- Same length rule; esMX uses this table too.
    ["Pick up"]="Aceptar",
    ["In log"]="En curso",
    ["Turn in"]="Entregar",
    ["Complete"]="Hecha",
    ["Guide step"]="Consejo",
    ["Done"]="Hecho",
    ["Loot here"]="Loot aquí",
    ["Accept inside"]="Aceptar dentro",
    ["Loot inside"]="Loot dentro",
    ["Follow-up"]="Siguiente",
    ["Follow-up in log"]="Sig. en curso",
    ["Follow-up needed"]="Falta siguiente",
    ["Pre-quest"]="Previa",
    ["Prereq"]="Previa",
    ["Level %s"]="Nivel %s",
    ["lv. %s"]="niv. %s",
    ["Easy"]="Fácil",
    ["Medium"]="Media",
    ["Hard"]="Duro",
    ["Effort: "]="Esfuerzo: ",
    ["Options"]="Opciones",
    ["Prep"]="Prep.",
    ["Map"]="Mapa",
    ["For you"]="Para ti",
    ["All"]="Todas",
    ["Quest XP: "]="XP misión: ",
    ["Quest XP: —"]="XP misión: —",
    ["Mark dungeon complete"]="Dungeon completado",
    ["No dungeons in your level range."]="Ningún dungeon para tu nivel.",
    ["Show dungeon entrance on map"]="Entrada del dungeon en el mapa",
    ["%s entrance"]="Entrada %s",
    ["Drag to resize the upper and lower panels"]="Arrastra para ajustar arriba/abajo",
    ["Right-click to restore the default split."]="Clic derecho para restablecer.",
    ["Pop-up when a rare shows up inside a dungeon."]="Aviso cuando aparece un raro en una mazmorra.",
    ["Nameplate skull"]="Calavera sobre la placa",
    ["A macro with /targetexact for the current dungeon's rares, refreshed whenever you enter a dungeon. Press it yourself while you run: the game does not let addons target for you."]="Una macro con /targetexact para los raros de la mazmorra actual, actualizada al entrar en cada mazmorra. Púlsala tú: el juego no deja que los addons seleccionen por ti.",
    ["Macro \"FDS Rares\" ready. Put it on a bar and press it while you run: it targets this dungeon's rares when they are around, and updates itself in every dungeon."]="Macro «FDS Rares» lista. Ponla en una barra y púlsala al avanzar: selecciona a los raros de esta mazmorra si están cerca y se actualiza en cada mazmorra.",
    ["Rare spotted"]="Raro detectado",
    ["Rare spotter"]="Detector de raros",
    ["Alerts"]="Avisos",
    ["Sound"]="Sonido",
    
    ["Rare spotted: %s"]="Raro detectado: %s",
    ["Unknown rare"]="Raro desconocido",
    
    ["Lv. "]="Niv. ",
    ["Share"]="Compart.",
    
    ["Pre"]="Pre",
    
    ["Starts"]="Inicio",
    ["Pin unavailable"]="Sin pin",
    ["Show entrance"]="Ver entrada",
    ["Show drop on map"]="Drop en mapa",
    ["Show giver on map"]="Ver quien la da",
    ["Show on map"]="En el mapa",
    ["Rewards"]="Premios",
    ["Follow-up "]="Sig. ",
    ["No Horde quest listed. Clear Deadmines for the Novice Spelunker challenge."]="Sin misión de la Horda. Las Deadmines cuentan para el reto Novice Spelunker.",
    ["Your quest progress"]="Tu progreso",
    ["Quest items to watch"]="Objetos de misión",
    ["Important preparation"]="Preparación clave",
    
    ["Ready to turn in"]="Para entregar",
    ["In your quest log"]="En tu registro",
    ["Still to pick up"]="Por aceptar",
    ["All quests for this dungeon are turned in."]="Todas las misiones de este dungeon están entregadas.",
    ["No quests for your character here."]="No hay misiones para tu personaje.",
    ["Turned in: %d"]="Entregadas: %d",
    ["Dungeon preparation"]="Preparación dungeon",
    ["No tracked quest steps"]="Sin pasos de misión",
    ["One step for each main quest accepted and each prerequisite completed. Shared steps count once. Follow-ups do not increase the total."]="Un paso por misión principal aceptada y por misión previa completada. Los pasos compartidos cuentan una vez; las continuaciones no suman.",
    ["Red: preparing or unfinished dungeon objectives. Yellow: objectives finished; turn-ins or follow-ups remain. Green: all turned in, including follow-ups for this dungeon."]="Rojo: preparación u objetivos pendientes. Amarillo: objetivos hechos, faltan entregas o continuaciones. Verde: todo entregado, incluidas las continuaciones.",
    ["All encounters"]="Todos los boss",
    ["All loot"]="Todo loot",
    ["Weapons"]="Armas",
    ["Armor, cloaks, shields and off-hands"]="Armadura, capas, escudos, mano izq.",
    ["Rings, trinkets and necklaces"]="Anillos, abalorios y collares",
    ["Boss information is not available yet."]="Aún no hay datos de boss.",
    ["Class"]="Clase",
    ["%s only"]="Solo %s",
    ["Equipment for your class"]="Equipo para tu clase",
    ["Includes armor and weapons your class can train to use. Does not rank upgrades or filter by your current level. Items with unknown equipment types are hidden."]="Armaduras y armas que tu clase puede aprender. Sin valorar mejoras ni filtrar por nivel. Se ocultan los items de tipo desconocido.",
    ["No items match these filters."]="Ningún item con estos filtros.",
    ["No equipment listed."]="Sin equipo.",
    
    
    ["%d drops with the current filters"]="%d drops con estos filtros",
    ["Choice reward"]="A elegir",
    ["Rare spawn"]="Rare",
    ["Encounter: "]="Boss: ",
    ["Head"]="Cabeza",
    ["Shoulder"]="Hombros",
    ["Chest"]="Pecho",
    ["Wrist"]="Muñeca",
    ["Hands"]="Manos",
    ["Waist"]="Cintura",
    ["Legs"]="Pierna",
    ["Feet"]="Pies",
    ["Back"]="Capa",
    ["Neck"]="Cuello",
    ["Trinket"]="Abalorio",
    ["Shield"]="Escudo",
    ["Ranged"]="A dist.",
    ["Cloth"]="Tela",
    ["Leather"]="Cuero",
    ["Mail"]="Malla",
    ["Plate"]="Placas",
    ["Sword"]="Espada",
    ["Axe"]="Hacha",
    ["Mace"]="Maza",
    ["Dagger"]="Daga",
    ["Staff"]="Bastón",
    ["Polearm"]="Asta",
    ["Wand"]="Varita",
    ["Bow"]="Arco",
    ["Gun"]="Fusil",
    ["Crossbow"]="Ballesta",
    ["Thrown"]="Arrojad.",
    ["Fist"]="Puño",
    ["Relic"]="Reliq.",
    ["A dungeon layout is not available for this instance yet."]="Aún no hay mapa para este dungeon.",
    ["Dungeon Scout location"]="Lugar de Dungeon Scout",
    ["Set a map pin for %s."]="Pin puesto para %s.",
    ["Map pin set for %s. Open your map (M) to see it."]="Pin puesto para %s. Abre tu mapa (M).",
    ["Show elite area on map"]="Mostrar la zona de élite en el mapa",
    ["This client cannot link map pins in chat."]="Este cliente no puede enlazar pines en el chat.",
    ["Elite area"]="Zona de élite",
    ["Encounter %d"]="Jefe %d",
    ["Click for loot and notes."]="Clic para botín y notas.",
    ["Auto-open: on"]="Abrir solo: sí",
    ["Auto-open: off"]="Abrir solo: no",
    ["World map"]="Mapa del mundo",
    ["Open this map when you open the world map inside the dungeon."]="Abrir este mapa al abrir el mapa del mundo dentro de la mazmorra.",
    ["Set a map pin for %s; the map opens after combat."]="Pin puesto para %s; el mapa se abre tras el combate.",
    ["The map for %s opens after combat."]="El mapa de %s se abre tras el combate.",
    ["Showing an approximate map marker for %s; this client did not accept a native pin."]="Marcador aproximado para %s; el cliente no aceptó el pin.",
    ["Next"]="Luego",
    ["Hide tracker"]="Ocultar",
    ["No unfinished quests for this dungeon."]="Sin misiones pendientes en este dungeon.",
    ["Left-click: open in guide · Right-click: map pin"]="Clic izq.: abrir en la guía · Clic der.: pin",
    ["Leveling route"]="Ruta de nivel",
    ["Level"]="Nivel",
    ["You are here"]="Estás aquí",
    ["Optional step"]="Opcional",
    ["Mark step done"]="Hecho",
    ["This route is written for the Horde. An Alliance route will follow."]="Esta ruta es para la Horda. Habrá una ruta de la Alianza.",
    ["Dungeons on this step"]="Dungeons aquí",
    
    ["Classic"]="Clásico",
    ["Dark"]="Oscuro",
    ["Language"]="Idioma",
    ["Auto"]="Auto",
    ["Reload now"]="Recargar",
    ["Reload the interface to switch the language."]="Recarga la interfaz para cambiar el idioma.",
    ["Auto follows your game client. Quest, item, boss and zone names come from the game itself whenever it knows them."]="Auto sigue tu cliente de juego. Los nombres de misiones, items, boss y zonas vienen del juego cuando los conoce.",
    ["Minimap button"]="Minimapa",
    ["Button"]="Botón",
    ["Show"]="Sí",
    ["Hide"]="No",
    ["On hover"]="Al pasar",
    ["Quest tracker"]="Tracker",
    ["Background"]="Fondo",
    ["On"]="Sí",
    ["Off"]="No",
    ["Movable"]="Libre",
    ["Locked"]="Fijo",
    ["Reset"]="Reset",
    ["Key bindings"]="Teclas",
    ["Controller"]="Mando", ["Navigation"]="Navegación",
    ["Uses WoW's own gamepad mode. D-pad moves, A selects, B goes back, LB/RB switch tabs, LT/RT switch dungeons, X pins, Y changes page."]="Usa el modo mando de WoW. Cruceta mueve, A elige, B vuelve, LB/RB cambian tabs, LT/RT dungeons, X fija, Y cambia de página.",
    ["Click, then press a key or controller button. Right-click (X) clears; Escape (B) cancels."]="Haz clic y pulsa una tecla o botón del mando. Clic derecho (X) borra; Esc (B) cancela.",
    ["Tracker nav"]="Nav tracker", ["Tracker navigation: A opens in the guide, X sets the map pin, Y collapses, B exits."]="Navegación del tracker: A abre la guía, X pone el pin, Y pliega, B sale.",
    -- Raids
    ["%d players"]="%d jugadores",
    
    ["Encounters (%d)"]="Boss (%d)",
    ["Extended"]="Extendido",
    ["Guide"]="Guide",
    ["Legacy challenge"]="Desafío Legacy",
    ["Lockouts for this character and your other characters."]="IDs de raid de este personaje y tus otros personajes.",
    
    
    
    
    
    
    
    ["Skull: defeated this ID · Check: defeated before"]="Calavera: derrotado esta ID · Marca: derrotado antes",
    ["Unlocks %s"]="Abre el %s",
    ["Your IDs"]="Tus IDs",
    ["Your raid IDs"]="Tus IDs de raid",
    ["Create macros"]="Crear macros", ["Leave combat to create macros."]="Macros tras el combate.", ["No free account macro slot. Free one in Game Menu › Macros and try again."]="No hay hueco de macro libre. Libera uno en Menú › Macros.", ["Macros ready: FDS Guide (/fds) and FDS Tracker (/fds nav). Place them on a controller action bar from Game Menu › Macros."]="Macros listas: FDS Guide (/fds) y FDS Tracker (/fds nav). Ponlas en una barra del mando desde Menú › Macros.", ["FDS Guide opens the guide, FDS Tracker navigates the tracker. Put them on a controller action bar."]="FDS Guide abre la guía, FDS Tracker navega el tracker. Ponlas en una barra del mando.",
    ["Leave combat to navigate the tracker."]="Navega el tracker tras el combate.",
    ["None"]="Nada",
    ["Change keybindings after combat."]="Cambia las teclas tras el combate.",
    ["Press key (Esc cancels)"]="Tecla (Esc)",
    ["That key could not be assigned."]="Tecla no asignable.",
    ["Left-click to assign; right-click to clear."]="Clic izq. asigna, clic der. borra.",
    ["Also available in WoW Key Bindings under Forever Dungeon Scout."]="También en las teclas de WoW, en Forever Dungeon Scout.",
    ["Left-click: guide | Right-click: tracker"]="Clic izq.: guía | Clic der.: tracker",
    ["Drag to move the minimap button."]="Arrastra para mover el botón.",
    ["loaded. Type /fds to open."]="cargado. Escribe /fds para abrir.",
}
A.locales.esMX=A.locales.esES

-- Stats tab (run tracking). Same style rules as above.
local STATS_TEXT={
deDE={
    ["Stats"]="Statistik", ["Dungeon stats"]="Dungeon-Statistik", ["All dungeons"]="Alle Dungeons",
    ["Unknown instance"]="Unbekannte Instanz", ["Unknown boss"]="Unbekannter Boss",
    ["XP"]="EP", ["+%d level(s)"]="+%d Stufe(n)",
    ["%d items"]="%d Items", 
    ["Your runs: not seen in %d kills"]="Deine Runs: in %d Kills nicht gesehen",
    ["Your runs: dropped %d× in %d kills (%d%%)"]="Deine Runs: %d× gedroppt in %d Kills (%d%%)",
    ["Today"]="Heute", ["Yesterday"]="Gestern", ["today"]="heute", ["yesterday"]="gestern", ["%d days ago"]="vor %d Tagen",
    ["%d runs"]="%d Runs", 
    ["End run"]="Run beenden",
    ["Vendor value"]="Händlerwert", 
    ["Runs"]="Runs", ["Levels gained"]="Stufenaufstiege", ["Boss kills"]="Boss-Kills", ["Full clears"]="Komplett",
    ["Avg. run time"]="Ø Run-Zeit", ["Time inside"]="Zeit drinnen", ["Fastest clear"]="Schnellster Clear",
    ["From kills"]="Durch Kills", 
    ["XP per hour"]="EP pro Stunde", 
    ["Quest XP"]="Quest-EP", 
    ["Gold"]="Gold", ["Spent"]="Ausgegeben", 
    ["Deaths"]="Tode", ["Per run"]="Pro Run", ["Wipes"]="Wipes", ["Mobs killed"]="Mobs getötet", 
    ["Loot"]="Loot", ["Dungeons"]="Dungeons", ["Dungeon"]="Dungeon", ["Avg. time"]="Ø Zeit",
    ["Last run"]="Letzter Run",
    ["Bosses and their drops"]="Bosse und ihre Drops", ["%d of %d killed"]="%d von %d getötet", ["Rare"]="Rare",
    ["%d kills"]="%d Kills", ["%d wipes"]="%d Wipes", ["best %s"]="beste %s", ["Not killed yet"]="Noch nicht getötet",
    ["Your loot"]="Dein Loot", 
    ["%d more items"]="%d weitere Items",
    ["fight %s"]="Kampf %s",
    ["Delete run"]="Run löschen", ["Delete this run from your stats?"]="Diesen Run aus der Statistik löschen?",
    ["Character"]="Charakter", ["Date"]="Datum", ["Time"]="Zeit", ["Bosses"]="Bosse", ["Show more (%d)"]="Mehr zeigen (%d)",
    ["All characters"]="Alle Charaktere", 
    ["Delete these stats"]="Diese Statistik löschen",
    ["Delete the %d runs shown (%s)? This cannot be undone."]="Die %d angezeigten Runs löschen (%s)? Das lässt sich nicht rückgängig machen.",
    ["All time"]="Gesamt", 
    ["Tracking"]="Erfassung", ["Chat summary"]="Chat-Fazit",
    ["Poor items"]="Schlecht", ["Common items"]="Gewöhnlich", ["Uncommon items"]="Ungewöhnlich", ["Rare items"]="Selten", ["Epic items"]="Episch", ["Legendary items"]="Legendär",
},
frFR={
    ["Stats"]="Statistiques", ["Dungeon stats"]="Statistiques de dungeon", ["All dungeons"]="Tous les dungeons",
    ["Unknown instance"]="Instance inconnue", ["Unknown boss"]="Boss inconnu",
    ["XP"]="XP", ["+%d level(s)"]="+%d niveau(x)",
    ["%d items"]="%d objets", 
    ["Your runs: not seen in %d kills"]="Tes runs : jamais vu en %d victoires",
    ["Your runs: dropped %d× in %d kills (%d%%)"]="Tes runs : tombé %d× en %d victoires (%d %%)",
    ["Today"]="Aujourd’hui", ["Yesterday"]="Hier", ["today"]="aujourd’hui", ["yesterday"]="hier", ["%d days ago"]="il y a %d jours",
    ["%d runs"]="%d runs", 
    ["End run"]="Terminer le run",
    ["Vendor value"]="Valeur marchande", 
    ["Runs"]="Runs", ["Levels gained"]="Niveaux gagnés", ["Boss kills"]="Boss tués", ["Full clears"]="Complets",
    ["Avg. run time"]="Durée moy.", ["Time inside"]="Temps à l’intérieur", ["Fastest clear"]="Meilleur temps",
    ["From kills"]="Par les victoires", 
    ["XP per hour"]="XP par heure", 
    ["Quest XP"]="XP quêtes", 
    ["Gold"]="Or", ["Spent"]="Dépensé", 
    ["Deaths"]="Morts", ["Per run"]="Par run", ["Wipes"]="Wipes", ["Mobs killed"]="Monstres tués", 
    ["Loot"]="Butin", ["Dungeons"]="Dungeons", ["Dungeon"]="Dungeon", ["Avg. time"]="Durée moy.",
    ["Last run"]="Dernier run",
    ["Bosses and their drops"]="Boss et leur butin", ["%d of %d killed"]="%d sur %d tués", ["Rare"]="Rare",
    ["%d kills"]="%d victoires", ["%d wipes"]="%d wipes", ["best %s"]="record %s", ["Not killed yet"]="Pas encore tué",
    ["Your loot"]="Ton butin", 
    ["%d more items"]="%d objets de plus",
    ["fight %s"]="combat %s",
    ["Delete run"]="Supprimer", ["Delete this run from your stats?"]="Supprimer ce run des statistiques ?",
    ["Character"]="Personnage", ["Date"]="Date", ["Time"]="Durée", ["Bosses"]="Boss", ["Show more (%d)"]="Afficher plus (%d)",
    ["All characters"]="Tous les persos", 
    ["Delete these stats"]="Supprimer ces stats",
    ["Delete the %d runs shown (%s)? This cannot be undone."]="Supprimer les %d runs affichés (%s) ? Action irréversible.",
    ["All time"]="Tout", 
    ["Tracking"]="Suivi", ["Chat summary"]="Résumé chat",
    ["Poor items"]="Médiocre", ["Common items"]="Commun", ["Uncommon items"]="Inhabituel", ["Rare items"]="Rare", ["Epic items"]="Épique", ["Legendary items"]="Légendaire",
},
esES={
    ["Stats"]="Estadísticas", ["Dungeon stats"]="Estadísticas de dungeon", ["All dungeons"]="Todos los dungeons",
    ["Unknown instance"]="Instancia desconocida", ["Unknown boss"]="Jefe desconocido",
    ["XP"]="XP", ["+%d level(s)"]="+%d nivel(es)",
    ["%d items"]="%d objetos", 
    ["Your runs: not seen in %d kills"]="Tus runs: no visto en %d muertes",
    ["Your runs: dropped %d× in %d kills (%d%%)"]="Tus runs: cayó %d× en %d muertes (%d%%)",
    ["Today"]="Hoy", ["Yesterday"]="Ayer", ["today"]="hoy", ["yesterday"]="ayer", ["%d days ago"]="hace %d días",
    ["%d runs"]="%d runs", 
    ["End run"]="Terminar run",
    ["Vendor value"]="Valor de venta", 
    ["Runs"]="Runs", ["Levels gained"]="Niveles ganados", ["Boss kills"]="Jefes muertos", ["Full clears"]="Completos",
    ["Avg. run time"]="Duración media", ["Time inside"]="Tiempo dentro", ["Fastest clear"]="Mejor tiempo",
    ["From kills"]="Por muertes", 
    ["XP per hour"]="XP por hora", 
    ["Quest XP"]="XP misiones", 
    ["Gold"]="Oro", ["Spent"]="Gastado", 
    ["Deaths"]="Muertes", ["Per run"]="Por run", ["Wipes"]="Wipes", ["Mobs killed"]="Enemigos muertos", 
    ["Loot"]="Botín", ["Dungeons"]="Dungeons", ["Dungeon"]="Dungeon", ["Avg. time"]="Media",
    ["Last run"]="Último run",
    ["Bosses and their drops"]="Jefes y su botín", ["%d of %d killed"]="%d de %d muertos", ["Rare"]="Raro",
    ["%d kills"]="%d muertes", ["%d wipes"]="%d wipes", ["best %s"]="mejor %s", ["Not killed yet"]="Aún sin matar",
    ["Your loot"]="Tu botín", 
    ["%d more items"]="%d objetos más",
    ["fight %s"]="combate %s",
    ["Delete run"]="Borrar run", ["Delete this run from your stats?"]="¿Borrar este run de tus estadísticas?",
    ["Character"]="Personaje", ["Date"]="Fecha", ["Time"]="Tiempo", ["Bosses"]="Jefes", ["Show more (%d)"]="Mostrar más (%d)",
    ["All characters"]="Todos los pjs", 
    ["Delete these stats"]="Borrar estas estadísticas",
    ["Delete the %d runs shown (%s)? This cannot be undone."]="¿Borrar los %d runs mostrados (%s)? No se puede deshacer.",
    ["All time"]="Todo", 
    ["Tracking"]="Registro", ["Chat summary"]="Resumen en chat",
    ["Poor items"]="Pobre", ["Common items"]="Común", ["Uncommon items"]="Poco común", ["Rare items"]="Raro", ["Epic items"]="Épico", ["Legendary items"]="Legendario",
},
}
for locale,strings in pairs(STATS_TEXT) do
    A.locales[locale]=A.locales[locale] or {}
    for key,value in pairs(strings) do A.locales[locale][key]=value end
end

-- Stats tab, run log, characters and mobs.
local STATS_TEXT_2={
deDE={
    ["%d items without a known vendor price are not included."]="%d Items ohne bekannten Händlerpreis fehlen.",
    ["Gave you XP"]="Gaben dir EP", ["Elites"]="Elites",
    
    ["Gold per hour"]="Gold pro Stunde", 
    ["Items looted"]="Items gelootet", 
    ["Characters"]="Charaktere",
    ["Mobs"]="Mobs", ["Realm"]="Realm", ["Grouped with"]="Gruppiert mit", ["Player"]="Spieler", 
    ["Full clear"]="Komplett", ["Entered"]="Betreten", ["Left"]="Verlassen",
    ["Entered to left"]="Betreten bis verlassen", 
    ["Overview"]="Übersicht", 
    ["Sunday"]="Sonntag", ["Monday"]="Montag", ["Tuesday"]="Dienstag", ["Wednesday"]="Mittwoch", ["Thursday"]="Donnerstag", ["Friday"]="Freitag", ["Saturday"]="Samstag",
    ["Grey"]="Grau", ["Green"]="Grün", ["Yellow"]="Gelb", ["Orange"]="Orange", ["Red"]="Rot",
},
frFR={
    ["%d items without a known vendor price are not included."]="%d objets sans prix marchand connu ne sont pas comptés.",
    ["Gave you XP"]="T’ont donné de l’XP", ["Elites"]="Élites",
    
    ["Gold per hour"]="Or par heure", 
    ["Items looted"]="Objets ramassés", 
    ["Characters"]="Personnages",
    ["Mobs"]="Monstres", ["Realm"]="Royaume", ["Grouped with"]="Groupé avec", ["Player"]="Joueur", 
    ["Full clear"]="Complet", ["Entered"]="Entré", ["Left"]="Sorti",
    ["Entered to left"]="Entrée à sortie", 
    ["Overview"]="Aperçu", 
    ["Sunday"]="Dimanche", ["Monday"]="Lundi", ["Tuesday"]="Mardi", ["Wednesday"]="Mercredi", ["Thursday"]="Jeudi", ["Friday"]="Vendredi", ["Saturday"]="Samedi",
    ["Grey"]="Gris", ["Green"]="Vert", ["Yellow"]="Jaune", ["Orange"]="Orange", ["Red"]="Rouge",
},
esES={
    ["%d items without a known vendor price are not included."]="%d objetos sin precio de venta conocido no se cuentan.",
    ["Gave you XP"]="Te dieron XP", ["Elites"]="Élites",
    
    ["Gold per hour"]="Oro por hora", 
    ["Items looted"]="Objetos despojados", 
    ["Characters"]="Personajes",
    ["Mobs"]="Enemigos", ["Realm"]="Reino", ["Grouped with"]="Agrupado con", ["Player"]="Jugador", 
    ["Full clear"]="Completo", ["Entered"]="Entrada", ["Left"]="Salida",
    ["Entered to left"]="De entrada a salida", 
    ["Overview"]="Resumen", 
    ["Sunday"]="Domingo", ["Monday"]="Lunes", ["Tuesday"]="Martes", ["Wednesday"]="Miércoles", ["Thursday"]="Jueves", ["Friday"]="Viernes", ["Saturday"]="Sábado",
    ["Grey"]="Gris", ["Green"]="Verde", ["Yellow"]="Amarillo", ["Orange"]="Naranja", ["Red"]="Rojo",
},
}
for locale,strings in pairs(STATS_TEXT_2) do
    A.locales[locale]=A.locales[locale] or {}
    for key,value in pairs(strings) do A.locales[locale][key]=value end
end

local STATS_TEXT_3={
deDE={["Looted and received"]="Gelootet und erhalten",["Items at vendor price"]="Items zum Händlerpreis",["From quests"]="Durch Quests",["  turned in outside"]="  draußen abgegeben",
    ["Group"]="Gruppe",["in progress"]="läuft",["Left and came back"]="Raus und zurück",["Not killed"]="Nicht getötet",
    ["Vendor value %s"]="Händlerwert %s",["Reputation"]="Ruf",
    ["No runs recorded here yet. Enter a dungeon and the run is tracked by itself."]="Hier sind noch keine Runs erfasst. Betritt einen Dungeon, der Run wird automatisch erfasst.",["Totals"]="Gesamt",["Runs"]="Runs"},
frFR={["Looted and received"]="Ramassé et reçu",["Items at vendor price"]="Objets au prix marchand",["From quests"]="Par les quêtes",["  turned in outside"]="  rendues dehors",
    ["Group"]="Groupe",["in progress"]="en cours",["Left and came back"]="Sorti et revenu",["Not killed"]="Pas tué",
    ["Vendor value %s"]="Valeur marchande %s",["Reputation"]="Réputation",
    ["No runs recorded here yet. Enter a dungeon and the run is tracked by itself."]="Aucun run enregistré ici. Entre dans un dungeon, le run est suivi tout seul.",["Totals"]="Totaux",["Runs"]="Runs"},
esES={["Looted and received"]="Despojado y recibido",["Items at vendor price"]="Objetos a precio de venta",["From quests"]="Por misiones",["  turned in outside"]="  entregadas fuera",
    ["Group"]="Grupo",["in progress"]="en curso",["Left and came back"]="Salió y volvió",["Not killed"]="Sin matar",
    ["Vendor value %s"]="Valor de venta %s",["Reputation"]="Reputación",
    ["No runs recorded here yet. Enter a dungeon and the run is tracked by itself."]="Aún no hay runs aquí. Entra en un dungeon y el run se registra solo.",["Totals"]="Totales",["Runs"]="Runs"},
}
for locale,strings in pairs(STATS_TEXT_3) do
    A.locales[locale]=A.locales[locale] or {}
    for key,value in pairs(strings) do A.locales[locale][key]=value end
end

local STATS_TEXT_4={
deDE={["XP/hour"]="EP/Std.",["Runs per level"]="Runs pro Stufe",["Items"]="Items",["Instances this hour"]="Instanzen diese Stunde",["next free"]="nächste frei",
    ["Levels"]="Stufen",["mostly %d"]="meist %d",["Share of the level"]="Anteil der Stufe",["Full · next instance at %s"]="Voll · nächste Instanz um %s",
    ["%d more now"]="noch %d frei",["inside"]="drinnen",
    ["reset %s · frees %s"]="Reset %s · frei %s",["frees %s (in %s)"]="frei %s (in %s)",["This reset"]="Diese ID-Woche"},
frFR={["XP/hour"]="XP/h",["Runs per level"]="Runs par niveau",["Items"]="Objets",["Instances this hour"]="Instances cette heure",["next free"]="prochaine libre",
    ["Levels"]="Niveaux",["mostly %d"]="surtout %d",["Share of the level"]="Part du niveau",["Full · next instance at %s"]="Plein · prochaine instance à %s",
    ["%d more now"]="encore %d",["inside"]="dedans",
    ["reset %s · frees %s"]="réinit. %s · libre %s",["frees %s (in %s)"]="libre %s (dans %s)",["This reset"]="Cette semaine"},
esES={["XP/hour"]="XP/h",["Runs per level"]="Runs por nivel",["Items"]="Objetos",["Instances this hour"]="Instancias esta hora",["next free"]="siguiente libre",
    ["Levels"]="Niveles",["mostly %d"]="sobre todo %d",["Share of the level"]="Parte del nivel",["Full · next instance at %s"]="Lleno · siguiente instancia a las %s",
    ["%d more now"]="%d más ahora",["inside"]="dentro",
    ["reset %s · frees %s"]="reinicio %s · libre %s",["frees %s (in %s)"]="libre %s (en %s)",["This reset"]="Este reinicio"},
}
for locale,strings in pairs(STATS_TEXT_4) do
    A.locales[locale]=A.locales[locale] or {}
    for key,value in pairs(strings) do A.locales[locale][key]=value end
end
for locale,text in pairs({deDE="keine Drops erfasst",frFR="aucun butin enregistré",esES="sin botín registrado"}) do
    A.locales[locale]["no drops recorded"]=text
end
for locale,t in pairs({
    deDE={["Instances"]="Instanzen",["still counting"]="zählt noch",},
    frFR={["Instances"]="Instances",["still counting"]="compte encore",},
    esES={["Instances"]="Instancias",["still counting"]="aún cuenta",},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["%s rested"]="%s erholt",["Rested bonus"]="Erholungsbonus",["Without rested"]="Ohne Erholung",["Without rested bonus."]="Ohne Erholungsbonus.",["With rested"]="Mit Erholung"},
    frFR={["%s rested"]="%s reposé",["Rested bonus"]="Bonus de repos",["Without rested"]="Sans repos",["Without rested bonus."]="Sans bonus de repos.",["With rested"]="Avec repos"},
    esES={["%s rested"]="%s descansado",["Rested bonus"]="Bonus de descanso",["Without rested"]="Sin descanso",["Without rested bonus."]="Sin bonus de descanso.",["With rested"]="Con descanso"},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["Deleted items"]="Gelöschte Items",["Deleted"]="Gelöscht",["deleted %d (%s)"]="gelöscht %d (%s)"},
    frFR={["Deleted items"]="Objets détruits",["Deleted"]="Détruits",["deleted %d (%s)"]="détruits %d (%s)"},
    esES={["Deleted items"]="Objetos destruidos",["Deleted"]="Destruidos",["deleted %d (%s)"]="destruidos %d (%s)"},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["Used items"]="Verbrauchte Items",["Used"]="Verbraucht",["used %d (%s)"]="verbraucht %d (%s)"},
    frFR={["Used items"]="Objets utilisés",["Used"]="Utilisés",["used %d (%s)"]="utilisés %d (%s)"},
    esES={["Used items"]="Objetos usados",["Used"]="Usados",["used %d (%s)"]="usados %d (%s)"},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={},
    frFR={},
    esES={},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["Home"]="Start",["Search dungeons, quests, items"]="Dungeons, Quests, Items suchen",["Quest progress"]="Questfortschritt",
        ["Pinned to the quest tracker"]="Im Questtracker angeheftet",["Completed dungeons are greyed out and move to the end."]="Erledigte Dungeons werden ausgegraut und ans Ende sortiert.",
        ["Results for \"%s\""]="Ergebnisse für „%s“",
        ["Nothing matches your search."]="Nichts passt zu deiner Suche.",
        ["%d/%d prepared"]="%d/%d vorbereitet",
        ["Dungeon map"]="Dungeonkarte",
        ["This dungeon needs special preparation."]="Dieser Dungeon braucht besondere Vorbereitung.",["Every boss"]="Alle Bosse",["Window size"]="Fenstergröße",
        },
    frFR={["Home"]="Accueil",["Search dungeons, quests, items"]="Chercher donjons, quêtes, objets",["Quest"]="Quête",["Quests"]="Quêtes",["Raids"]="Raids",
        ["Quest progress"]="Progression des quêtes",["Pinned to the quest tracker"]="Épinglé au suivi de quêtes",
        ["Completed dungeons are greyed out and move to the end."]="Les donjons terminés sont grisés et placés à la fin.",["Results for \"%s\""]="Résultats pour « %s »",
        ["Nothing matches your search."]="Aucun résultat.",
        ["%d/%d prepared"]="%d/%d préparé",["Dungeon map"]="Carte du donjon",
        ["This dungeon needs special preparation."]="Ce donjon demande une préparation particulière.",["Every boss"]="Tous les boss",
        ["Window size"]="Taille",},
    esES={["Home"]="Inicio",["Search dungeons, quests, items"]="Buscar mazmorras, misiones, objetos",["Quest"]="Misión",["Quests"]="Misiones",["Raids"]="Bandas",
        ["Boss"]="Jefe",["Quest progress"]="Progreso de misiones",["Pinned to the quest tracker"]="Fijada en el seguimiento",
        ["Completed dungeons are greyed out and move to the end."]="Las mazmorras completadas se atenúan y van al final.",["Results for \"%s\""]="Resultados para «%s»",
        ["Nothing matches your search."]="Ningún resultado.",
        ["%d/%d prepared"]="%d/%d preparado",["Dungeon map"]="Mapa de la mazmorra",
        ["This dungeon needs special preparation."]="Esta mazmorra requiere preparación especial.",["Every boss"]="Todos los jefes",
        ["Window size"]="Tamaño",},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["Show in quest tracker"]="Im Questtracker zeigen",["Adds a small quest tracker on the right side of your screen with this dungeon's quests and their next steps."]="Zeigt rechts am Bildschirm einen kleinen Questtracker mit den Quests dieses Dungeons und ihren nächsten Schritten.",
        ["Tick \"Show in quest tracker\" on a dungeon to see its quests here."]="Hake bei einem Dungeon „Im Questtracker zeigen“ an, um seine Quests hier zu sehen.",
        ["Shareable"]="Teilbar",["Not shareable"]="Nicht teilbar",["General"]="Allgemein",["Scales the whole guide window."]="Skaliert das ganze Fenster.",
        ["The FDS button on the minimap opens the guide."]="Der FDS-Knopf an der Minimap öffnet den Guide.",["Show the quest tracker"]="Questtracker zeigen",
        ["Tick \"Show in quest tracker\" on a dungeon to follow its quests on the right side of your screen. Click a quest there to open it in the guide, right-click it for its map pin."]="Hake bei einem Dungeon „Im Questtracker zeigen“ an, um seine Quests rechts am Bildschirm zu verfolgen. Klick auf eine Quest öffnet sie im Guide, Rechtsklick setzt die Kartenmarkierung.",
        ["Tracker background"]="Tracker-Hintergrund",["Tracker size"]="Tracker-Größe",["Scales the quest tracker."]="Skaliert den Quest-Tracker.",["A dark backdrop behind the tracker."]="Dunkler Hintergrund hinter dem Tracker.",["Lock tracker position"]="Trackerposition sperren",
        ["Drag the tracker by its title while it is unlocked."]="Zieh den Tracker am Titel, solange er nicht gesperrt ist.",["Tracker position"]="Trackerposition",
        ["Moves the tracker back to the right side of the screen."]="Setzt den Tracker zurück an den rechten Bildschirmrand.",["Open the guide"]="Guide öffnen",
        ["Show or hide the tracker"]="Tracker ein/aus",["Navigate the tracker"]="Tracker navigieren",["Track dungeon runs"]="Dungeon-Runs erfassen",
        ["Records time, XP, gold, kills and drops for every run."]="Erfasst Zeit, XP, Gold, Kills und Drops jedes Runs.",["A short chat line with the run's numbers when you leave a dungeon."]="Eine kurze Chatzeile mit den Werten, wenn du einen Dungeon verlässt.",
        ["Instance limit in chat"]="Instanzlimit im Chat",["Adds how many instances you have used this hour to the chat line."]="Zeigt in der Chatzeile, wie viele Instanzen du diese Stunde genutzt hast.",
        ["Drop counts in tooltips"]="Dropzahlen im Tooltip",["Item tooltips show how often an item dropped in your runs."]="Item-Tooltips zeigen, wie oft ein Item in deinen Runs gedroppt ist.",
        ["Announce instance resets"]="Instanzresets melden",["Tells your party or raid when you reset instances."]="Sagt deiner Gruppe oder deinem Raid, wenn du Instanzen zurücksetzt.",
        ["Rare alerts"]="Rare-Hinweise",["Marks the rare's nameplate with a skull."]="Markiert die Namensplakette des Rares mit einem Totenkopf.",["Plays a sound with the alert."]="Spielt einen Ton zum Hinweis.",
        ["Rare macro"]="Rare-Makro",["Create macro"]="Makro erstellen",["Controller navigation"]="Controller-Navigation",["Controller macros"]="Controller-Makros",
        ["Overview"]="Übersicht",["Run"]="Run",["Duration"]="Dauer",["No loot recorded here yet."]="Hier wurde noch kein Loot erfasst.",["Vendor value"]="Händlerwert"},
    frFR={["Show in quest tracker"]="Afficher dans le suivi",["Adds a small quest tracker on the right side of your screen with this dungeon's quests and their next steps."]="Ajoute un petit suivi de quêtes à droite de l’écran avec les quêtes de ce donjon et leurs prochaines étapes.",
        ["Tick \"Show in quest tracker\" on a dungeon to see its quests here."]="Cochez « Afficher dans le suivi » sur un donjon pour voir ses quêtes ici.",
        ["Shareable"]="Partageable",["Not shareable"]="Non partageable",["General"]="Général",["Scales the whole guide window."]="Change la taille de toute la fenêtre.",
        ["The FDS button on the minimap opens the guide."]="Le bouton FDS de la minicarte ouvre le guide.",["Show the quest tracker"]="Afficher le suivi",
        ["Tick \"Show in quest tracker\" on a dungeon to follow its quests on the right side of your screen. Click a quest there to open it in the guide, right-click it for its map pin."]="Cochez « Afficher dans le suivi » sur un donjon pour suivre ses quêtes à droite de l’écran. Clic sur une quête : l’ouvrir dans le guide ; clic droit : son repère sur la carte.",
        ["Tracker background"]="Fond du suivi",["Tracker size"]="Taille du suivi",["Scales the quest tracker."]="Change la taille du suivi des quêtes.",["A dark backdrop behind the tracker."]="Un fond sombre derrière le suivi.",["Lock tracker position"]="Verrouiller le suivi",
        ["Drag the tracker by its title while it is unlocked."]="Déplacez le suivi par son titre tant qu’il n’est pas verrouillé.",["Tracker position"]="Position du suivi",
        ["Moves the tracker back to the right side of the screen."]="Remet le suivi à droite de l’écran.",["Open the guide"]="Ouvrir le guide",
        ["Show or hide the tracker"]="Afficher/masquer le suivi",["Navigate the tracker"]="Naviguer dans le suivi",["Track dungeon runs"]="Suivre les runs",
        ["Records time, XP, gold, kills and drops for every run."]="Enregistre temps, XP, or, victimes et butin de chaque run.",["A short chat line with the run's numbers when you leave a dungeon."]="Une courte ligne de discussion avec les chiffres du run en quittant un donjon.",
        ["Instance limit in chat"]="Limite d’instances",["Adds how many instances you have used this hour to the chat line."]="Ajoute le nombre d’instances utilisées cette heure.",
        ["Drop counts in tooltips"]="Butins dans les infobulles",["Item tooltips show how often an item dropped in your runs."]="Les infobulles indiquent combien de fois l’objet est tombé.",
        ["Announce instance resets"]="Annoncer les réinit.",["Tells your party or raid when you reset instances."]="Prévient le groupe ou le raid quand vous réinitialisez.",
        ["Rare alerts"]="Alertes de rares",["Marks the rare's nameplate with a skull."]="Marque la barre du rare d’un crâne.",["Plays a sound with the alert."]="Joue un son avec l’alerte.",
        ["Rare macro"]="Macro des rares",["Create macro"]="Créer la macro",["Controller navigation"]="Navigation manette",["Controller macros"]="Macros manette",
        ["Overview"]="Aperçu",["Run"]="Run",["Duration"]="Durée",["No loot recorded here yet."]="Aucun butin enregistré ici.",["Vendor value"]="Valeur marchande"},
    esES={["Show in quest tracker"]="Mostrar en el seguimiento",["Adds a small quest tracker on the right side of your screen with this dungeon's quests and their next steps."]="Añade un pequeño seguimiento a la derecha de la pantalla con las misiones de esta mazmorra y sus próximos pasos.",
        ["Tick \"Show in quest tracker\" on a dungeon to see its quests here."]="Marca «Mostrar en el seguimiento» en una mazmorra para ver aquí sus misiones.",
        ["Shareable"]="Compartible",["Not shareable"]="No compartible",["General"]="General",["Scales the whole guide window."]="Cambia el tamaño de toda la ventana.",
        ["The FDS button on the minimap opens the guide."]="El botón FDS del minimapa abre la guía.",["Show the quest tracker"]="Mostrar el seguimiento",
        ["Tick \"Show in quest tracker\" on a dungeon to follow its quests on the right side of your screen. Click a quest there to open it in the guide, right-click it for its map pin."]="Marca «Mostrar en el seguimiento» en una mazmorra para seguir sus misiones a la derecha. Clic en una misión: abrirla en la guía; clic derecho: su marca en el mapa.",
        ["Tracker background"]="Fondo del seguimiento",["Tracker size"]="Tamaño del seguimiento",["Scales the quest tracker."]="Cambia el tamaño del seguimiento de misiones.",["A dark backdrop behind the tracker."]="Un fondo oscuro detrás del seguimiento.",["Lock tracker position"]="Bloquear el seguimiento",
        ["Drag the tracker by its title while it is unlocked."]="Arrastra el seguimiento por su título mientras no esté bloqueado.",["Tracker position"]="Posición del seguimiento",
        ["Moves the tracker back to the right side of the screen."]="Devuelve el seguimiento a la derecha de la pantalla.",["Open the guide"]="Abrir la guía",
        ["Show or hide the tracker"]="Mostrar u ocultar el seguimiento",["Navigate the tracker"]="Navegar el seguimiento",["Track dungeon runs"]="Registrar runs",
        ["Records time, XP, gold, kills and drops for every run."]="Registra tiempo, XP, oro, muertes y botín de cada run.",["A short chat line with the run's numbers when you leave a dungeon."]="Una línea breve en el chat con los datos al salir de una mazmorra.",
        ["Instance limit in chat"]="Límite de instancias",["Adds how many instances you have used this hour to the chat line."]="Añade cuántas instancias usaste esta hora.",
        ["Drop counts in tooltips"]="Botín en descripciones",["Item tooltips show how often an item dropped in your runs."]="Las descripciones muestran cuántas veces cayó el objeto.",
        ["Announce instance resets"]="Anunciar reinicios",["Tells your party or raid when you reset instances."]="Avisa al grupo o banda cuando reinicias instancias.",
        ["Rare alerts"]="Avisos de raros",["Marks the rare's nameplate with a skull."]="Marca la placa del raro con una calavera.",["Plays a sound with the alert."]="Reproduce un sonido con el aviso.",
        ["Rare macro"]="Macro de raros",["Create macro"]="Crear macro",["Controller navigation"]="Navegación con mando",["Controller macros"]="Macros de mando",
        ["Overview"]="Resumen",["Run"]="Run",["Duration"]="Duración",["No loot recorded here yet."]="Aún no hay botín registrado.",["Vendor value"]="Valor de venta"},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["Dungeon quest"]="Dungeonquest",["Adds a small quest tracker on the right side of your screen with this dungeon's quests and their next steps. Only one dungeon is tracked at a time."]="Zeigt rechts am Bildschirm einen kleinen Questtracker mit den Quests dieses Dungeons. Es wird immer nur ein Dungeon verfolgt."},
    frFR={["Dungeon quest"]="Quête du donjon",["Adds a small quest tracker on the right side of your screen with this dungeon's quests and their next steps. Only one dungeon is tracked at a time."]="Ajoute un petit suivi à droite de l’écran avec les quêtes de ce donjon. Un seul donjon est suivi à la fois."},
    esES={["Dungeon quest"]="Misión de mazmorra",["Adds a small quest tracker on the right side of your screen with this dungeon's quests and their next steps. Only one dungeon is tracked at a time."]="Añade un pequeño seguimiento a la derecha con las misiones de esta mazmorra. Solo se sigue una mazmorra a la vez."},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["Starts a quest"]="Startet eine Quest",["Click to open the quest."]="Klicken öffnet die Quest.",["Show this boss's loot"]="Loot dieses Bosses zeigen",["Mouse wheel zooms, drag to move, right-click shows the whole floor."]="Mausrad zoomt, Ziehen verschiebt, Rechtsklick zeigt die ganze Ebene."},
    frFR={["Starts a quest"]="Commence une quête",["Click to open the quest."]="Cliquez pour ouvrir la quête.",["Show this boss's loot"]="Voir le butin de ce boss",["Mouse wheel zooms, drag to move, right-click shows the whole floor."]="Molette : zoom, glisser : déplacer, clic droit : tout l’étage."},
    esES={["Starts a quest"]="Inicia una misión",["Click to open the quest."]="Clic para abrir la misión.",["Show this boss's loot"]="Ver el botín de este jefe",["Mouse wheel zooms, drag to move, right-click shows the whole floor."]="Rueda: zoom, arrastrar: mover, clic derecho: toda la planta."},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["part of %s"]="Teil von %s",["Starts the quest %s"]="Startet die Quest %s",["drops from %s"]="Beute von %s",["Drops from %s"]="Beute von %s",["Quest reward: %s"]="Questbelohnung: %s",["Show all %d results"]="Alle %d Ergebnisse zeigen",["%d more – type more of the name to narrow it down."]="%d weitere – gib mehr vom Namen ein, um einzugrenzen."},
    frFR={["part of %s"]="fait partie de %s",["Starts the quest %s"]="Commence la quête %s",["drops from %s"]="butin de %s",["Drops from %s"]="Butin de %s",["Quest reward: %s"]="Récompense de quête : %s",["Show all %d results"]="Voir les %d résultats",["%d more – type more of the name to narrow it down."]="%d de plus – précisez le nom pour affiner."},
    esES={["part of %s"]="parte de %s",["Starts the quest %s"]="Inicia la misión %s",["drops from %s"]="botín de %s",["Drops from %s"]="Botín de %s",["Quest reward: %s"]="Recompensa de misión: %s",["Show all %d results"]="Ver los %d resultados",["%d more – type more of the name to narrow it down."]="%d más – escribe más del nombre para acotar."},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["Not met yet"]="Noch nicht getroffen",["%d rewards"]="%d Belohnungen",["reached"]="erreicht",["%d items"]="%d Gegenstände",["%d of %d factions met"]="%d von %d Fraktionen getroffen",},
    frFR={["Not met yet"]="Pas encore rencontrée",["%d rewards"]="%d récompenses",["reached"]="atteint",["%d items"]="%d objets",["%d of %d factions met"]="%d factions rencontrées sur %d",},
    esES={["Not met yet"]="Aún sin conocer",["%d rewards"]="%d recompensas",["reached"]="alcanzado",["%d items"]="%d objetos",["%d of %d factions met"]="%d de %d facciones conocidas",},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["Shift-click to post the location in chat."]="Umschalt-Klick postet den Ort im Chat.",["Reload the interface now to use the new window size?"]="Interface jetzt neu laden, um die neue Fenstergröße zu nutzen?",["No quests are listed for this dungeon yet."]="Für diesen Dungeon sind noch keine Quests aufgeführt.",["Reputation reward: %s"]="Rufbelohnung: %s",["Your dungeon stats"]="Deine Dungeon-Statistik",["More results"]="Weitere Ergebnisse",["All factions"]="Alle Fraktionen",["Steamwheedle Cartel"]="Dampfdruckkartell",["Raids and dungeons"]="Schlachtzüge und Dungeons",["Other factions"]="Weitere Fraktionen",["PvP"]="PvP",["Abilities: "]="Fähigkeiten: "},
    frFR={["Shift-click to post the location in chat."]="Maj-clic pour publier l'emplacement dans le chat.",["Reload the interface now to use the new window size?"]="Recharger l’interface maintenant pour appliquer la nouvelle taille ?",["No quests are listed for this dungeon yet."]="Aucune quête n’est encore répertoriée pour ce dungeon.",["Reputation reward: %s"]="Récompense de réputation : %s",["Your dungeon stats"]="Vos statistiques de dungeon",["More results"]="Autres résultats",["All factions"]="Toutes les factions",["Steamwheedle Cartel"]="Cartel Gentepression",["Raids and dungeons"]="Raids et dungeons",["Other factions"]="Autres factions",["PvP"]="JcJ",["Abilities: "]="Techniques : "},
    esES={["Shift-click to post the location in chat."]="Mayús-clic para publicar el lugar en el chat.",["Reload the interface now to use the new window size?"]="¿Recargar la interfaz ahora para usar el nuevo tamaño?",["No quests are listed for this dungeon yet."]="Aún no hay misiones para este dungeon.",["Reputation reward: %s"]="Recompensa de reputación: %s",["Your dungeon stats"]="Tus estadísticas de dungeon",["More results"]="Más resultados",["All factions"]="Todas las facciones",["Steamwheedle Cartel"]="Cártel Bonvapor",["Raids and dungeons"]="Bandas y dungeons",["Other factions"]="Otras facciones",["PvP"]="JcJ",["Abilities: "]="Habilidades: "},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["No items need a standing with this faction."]="Keine Gegenstände dieser Fraktion verlangen einen Ruf.",["Search results"]="Suchergebnisse"},
    frFR={["No items need a standing with this faction."]="Aucun objet de cette faction ne demande de réputation.",["Search results"]="Résultats de recherche"},
    esES={["No items need a standing with this faction."]="Ningún objeto de esta facción requiere reputación.",["Search results"]="Resultados de búsqueda"},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["Delete all stats"]="Alle Statistiken löschen",["Delete older than 30 days"]="Älter als 30 Tage löschen",["Delete the %d runs older than 30 days? Newer runs stay. This cannot be undone."]="Die %d Runs löschen, die älter als 30 Tage sind? Neuere bleiben. Das lässt sich nicht rückgängig machen."},
    frFR={["Delete all stats"]="Supprimer toutes les stats",["Delete older than 30 days"]="Supprimer après 30 jours",["Delete the %d runs older than 30 days? Newer runs stay. This cannot be undone."]="Supprimer les %d runs de plus de 30 jours ? Les plus récents restent. Action définitive."},
    esES={["Delete all stats"]="Borrar todas las estadísticas",["Delete older than 30 days"]="Borrar más de 30 días",["Delete the %d runs older than 30 days? Newer runs stay. This cannot be undone."]="¿Borrar los %d runs de hace más de 30 días? Los recientes se quedan. No se puede deshacer."},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["No quests are listed for this raid yet."]="Für diesen Raid sind noch keine Quests eingetragen.",["No map is available for this raid yet."]="Für diesen Raid gibt es noch keine Karte.",["Not saved"]="Nicht gespeichert",["Nothing to prepare for this dungeon."]="Für diesen Dungeon gibt es nichts vorzubereiten.",["Raid ID %s"]="Raid-ID %s",["%d/%d defeated · resets in %s"]="%d/%d besiegt · Reset in %s"},
    frFR={["No quests are listed for this raid yet."]="Aucune quête n’est encore listée pour ce raid.",["No map is available for this raid yet."]="Aucune carte n’est encore disponible pour ce raid.",["Not saved"]="Pas sauvegardé",["Nothing to prepare for this dungeon."]="Rien à préparer pour ce donjon.",["Raid ID %s"]="ID de raid %s",["%d/%d defeated · resets in %s"]="%d/%d vaincus · reset dans %s"},
    esES={["No quests are listed for this raid yet."]="Aún no hay misiones para esta banda.",["No map is available for this raid yet."]="Aún no hay mapa para esta banda.",["Not saved"]="Sin guardar",["Nothing to prepare for this dungeon."]="No hay nada que preparar para esta mazmorra.",["Raid ID %s"]="ID de raid %s",["%d/%d defeated · resets in %s"]="%d/%d derrotados · reinicio en %s"},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({deDE={["XP/h"]="EP/h"},frFR={["XP/h"]="XP/h"},esES={["XP/h"]="XP/h"}}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["Last"]="Zuletzt",["Delete stats for %s"]="Statistik von %s löschen"},
    frFR={["Last"]="Dernier",["Delete stats for %s"]="Supprimer les stats de %s"},
    esES={["Last"]="Último",["Delete stats for %s"]="Borrar estadísticas de %s"},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["/h"]="/Std.",["Item"]="Gegenstand",["Optional"]="Optional",["Tracker"]="Tracker"},
    frFR={["/h"]="/h",["Item"]="Objet",["Optional"]="Facultatif",["Tracker"]="Suivi"},
    esES={["/h"]="/h",["Item"]="Objeto",["Optional"]="Opcional",["Tracker"]="Seguimiento"},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["Boss tactics"]="Boss-Taktiken"},
    frFR={["Boss tactics"]="Tactiques des boss"},
    esES={["Boss tactics"]="Tácticas de jefes"},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["Click to see what it turns into."]="Klicken: zeigt, wozu es wird.",["Loren Ravenlock (%s) turns it in with the quest %s (%s)."]="Loren Ravenlock (%s) tauscht es mit der Quest %s (%s).",["Mount Hyjal"]="Hyjal",["Holy"]="Heilig",["Shadow"]="Schatten",["Restoration"]="Wiederherstellung",["Tank"]="Tank",["Feral"]="Wilder Kampf",["Balance"]="Gleichgewicht",["Damage"]="Schaden",["Retribution"]="Vergeltung",["Enhancement"]="Verstärkung",["Elemental"]="Elementar"},
    frFR={["Click to see what it turns into."]="Cliquez pour voir ce qu’il devient.",["Loren Ravenlock (%s) turns it in with the quest %s (%s)."]="Loren Ravenlock (%s) l’échange avec la quête %s (%s).",["Mount Hyjal"]="Mont Hyjal",["Holy"]="Sacré",["Shadow"]="Ombre",["Restoration"]="Restauration",["Tank"]="Tank",["Feral"]="Combat farouche",["Balance"]="Équilibre",["Damage"]="Dégâts",["Retribution"]="Vindicte",["Enhancement"]="Amélioration",["Elemental"]="Élémentaire"},
    esES={["Click to see what it turns into."]="Haz clic para ver en qué se convierte.",["Loren Ravenlock (%s) turns it in with the quest %s (%s)."]="Loren Ravenlock (%s) lo cambia con la misión %s (%s).",["Mount Hyjal"]="Monte Hyjal",["Holy"]="Sagrado",["Shadow"]="Sombras",["Restoration"]="Restauración",["Tank"]="Tanque",["Feral"]="Combate feral",["Balance"]="Equilibrio",["Damage"]="Daño",["Retribution"]="Reprensión",["Enhancement"]="Mejora",["Elemental"]="Elemental"},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["Search loot"]="Beute suchen"},
    frFR={["Search loot"]="Chercher du butin"},
    esES={["Search loot"]="Buscar botín"},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
for locale,t in pairs({
    deDE={["Tier set"]="Tier-Set",["Tier piece from %s"]="Tier-Teil aus %s"},
    frFR={["Tier set"]="Ensemble de tier",["Tier piece from %s"]="Pièce de tier contre %s"},
    esES={["Tier set"]="Conjunto de tier",["Tier piece from %s"]="Pieza de tier de %s"},
}) do for k,v in pairs(t) do A.locales[locale][k]=v end end
