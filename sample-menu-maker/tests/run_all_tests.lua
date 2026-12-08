-- Runs all individual unit tests (which must be required individually here).

local lu = require("luaunit")

require("tests.test_dialogs")
require("tests.test_maker")
require("tests.test_sample_menu")

os.exit(lu.LuaUnit.run())
