-- The self-test scenario reflow (see selftest/runner.lua).
local pages = require("selftest/pages")

-- H18: the scenario pages with a paged book reflowed (BOOK=petroff).
local function reflow(t, plugin)
    return pages(t, plugin, true)
end

return reflow
