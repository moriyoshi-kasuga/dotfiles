local paths = require("./paths.luau")

function onQuery(query)
  launcher.setResults(query, paths.results("/home/" .. query))
end

function onActivate(id)
  paths.open(id)
end
