-- {{< dw CHART_ID height=400 title="..." >}}
--
-- Bettet eine veröffentlichte Datawrapper-Grafik als iframe ein. Das Skript,
-- das die iframes lädt und ihre Höhe anpasst, bringt der Shortcode selbst mit.
-- Herkunft: Chart-Chill (_extensions/dw), hier ohne Eintrag im YAML-Kopf.
-- Die Kurzform {{dw CHART_ID}} übernimmt der Filter dw-kurzform.lua.

local dw_iframe = dofile(quarto.utils.resolve_path("dw-iframe.lua"))

return {
  ["dw"] = function(args, kwargs)
    return dw_iframe(
      pandoc.utils.stringify(args[1] or ""),
      pandoc.utils.stringify(kwargs["height"] or ""),
      pandoc.utils.stringify(kwargs["title"] or "")
    )
  end
}
