<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Wallpaper Websites</title>
  <desc>A browser window in the theme's colors: a pale address bar over a landscape page (hills in the paper color, a sun in the highlight), with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <!-- Its silhouette, as one hard shadow. -->
  <path d="M76 106h360v300h-360z" fill="{{ icon_shadow }}" transform="translate(0 10)"/>
  <!-- The page: the main color behind hills and a sun. -->
  <path d="M76 106h360v300h-360z" fill="url(#main)" stroke="{{ icon_edge }}" stroke-width="3"/>
  <path d="M352 236a28 28 0 1 0 0.1 0z" fill="{{ icon_mark }}" transform="translate(-28 0)"/>
  <path d="M77.5 404.5L190 272l78 92 52-56 114.5 96.5z" fill="{{ icon_paper }}"/>
  <!-- The browser bar with its address field. -->
  <path d="M77.5 107.5h357v54h-357z" fill="{{ icon_paper }}"/>
  <path d="M112 124h288v20h-288z" fill="{{ icon_body }}"/>
</svg>
