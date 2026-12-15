-- Gemeinsamer Teil von Shortcode (dw.lua) und Kurzform-Filter (dw-kurzform.lua):
-- aus Chart-ID und Optionen das iframe bauen. Wird per dofile geladen und
-- gibt die Funktion zurück.

local function escape_attr(s)
  return (s:gsub("&", "&amp;"):gsub('"', "&quot;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- Das Skript, das die iframes lädt und ihre Höhe anpasst, nur einmal pro
-- Dokument einbinden. Shortcode und Filter laden dieses Modul getrennt,
-- darum merkt sich das eine globale Variable.
local function include_script()
  if not DW_SCRIPT_INCLUDED then
    quarto.doc.include_file("after-body", "dw-embed.html")
    DW_SCRIPT_INCLUDED = true
  end
end

return function(id, height, title)
  if id == "TODO" then
    return pandoc.Span("Dieses Chart folgt noch.", {class = "dw-placeholder"})
  end
  if not id:match("^%w+$") then
    error("dw: ungültige Datawrapper-ID '" .. id .. "'")
  end

  if not (height or ""):match("^%d+$") then height = "400" end
  if (title or "") == "" then title = "Datawrapper-Grafik" end

  -- without version number Datawrapper serves the latest published version
  local url = "https://datawrapper.dwcdn.net/" .. id .. "/"

  if not quarto.doc.is_format("html") then
    return pandoc.Link(title, url)
  end

  include_script()

  -- data-dw-src statt src: Mit embed-resources würde Quarto die Grafik sonst
  -- in die HTML-Datei hineinkopieren. Das Skript setzt src erst im Browser.
  return pandoc.RawInline("html", string.format(
    '<iframe title="%s" data-dw-src="%s" scrolling="no" frameborder="0" style="width: 100%%; border: none;" height="%s"></iframe>',
    escape_attr(title), url, height
  ))
end
