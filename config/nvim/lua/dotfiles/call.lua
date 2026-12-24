return function(module, name, ...)
  local bound, count = { ... }, select("#", ...)
  return function(...)
    local fn = require(module)[name]
    if count > 0 then
      return fn(unpack(bound, 1, count))
    end
    return fn(...)
  end
end
