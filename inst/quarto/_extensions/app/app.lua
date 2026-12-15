-- {{< app URL height=700 title="..." >}}
--
-- Bettet eine DER-STANDARD-App (z. B. von b.staticfiles.at) als iframe ein.
-- Die Apps melden ihre Höhe über das CMS-Protokoll "dst.dom.resizeIframe",
-- nicht wie Datawrapper. Das Skript dafür bringt der Shortcode selbst mit.

local function escape_attr(s)
  return (s:gsub("&", "&amp;"):gsub('"', "&quot;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local script_included = false

return {
  ["app"] = function(args, kwargs)
    local url = pandoc.utils.stringify(args[1] or "")
    if not url:match("^https://") then
      error("app shortcode: URL muss mit https:// beginnen, war '" .. url .. "'")
    end

    local height = pandoc.utils.stringify(kwargs["height"] or "")
    if not height:match("^%d+$") then height = "700" end

    local title = pandoc.utils.stringify(kwargs["title"] or "")
    if title == "" then title = "Interaktive Grafik" end

    if not quarto.doc.is_format("html") then
      return pandoc.Link(title, url)
    end

    if not script_included then
      quarto.doc.include_file("after-body", "app-embed.html")
      script_included = true
    end

    -- data-app-src statt src: Mit embed-resources würde Quarto die App sonst
    -- in die HTML-Datei hineinkopieren. Das Skript setzt src erst im Browser.
    return pandoc.RawInline("html", string.format(
      '<iframe title="%s" data-app-src="%s" scrolling="no" frameborder="0" style="width: 100%%; border: none;" height="%s"></iframe>',
      escape_attr(title), escape_attr(url), height
    ))
  end
}
