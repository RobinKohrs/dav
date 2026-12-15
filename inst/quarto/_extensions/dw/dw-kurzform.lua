-- {{dw CHART_ID height=400 title="..."}}
--
-- Die Kurzform ohne spitze Klammern, wie Robin sie in Typiful schreibt. Quarto
-- kennt sie als Shortcode nicht und würde sie als Text ausgeben. Dieser
-- Filter ersetzt einen Absatz, der nur aus der Kurzform besteht, durch
-- dasselbe iframe wie der Shortcode. Im YAML-Kopf: filters: [dw].

local dw_iframe = dofile(quarto.utils.resolve_path("dw-iframe.lua"))

-- Mit lang: de macht Pandoc aus "..." typografische Anführungszeichen.
-- Darum alle Formen als Begrenzer zulassen. Einzeln ersetzen: In einer
-- Lua-Zeichenklasse wie [„“] stünde jedes UTF-8-Byte für sich.
local function normalize_quotes(s)
  for _, q in ipairs({ "„", "“", "”" }) do
    s = s:gsub(q, '"')
  end
  return s
end

local function option(rest, key)
  return rest:match(key .. '="([^"]*)"') or rest:match(key .. "=(%S+)")
end

function Para(el)
  local text = normalize_quotes(pandoc.utils.stringify(el))
  local id, rest = text:match("^%s*{{%s*dw%s+(%w+)(.-)}}%s*$")
  if not id then return nil end
  return pandoc.Plain({ dw_iframe(id, option(rest, "height"), option(rest, "title")) })
end
