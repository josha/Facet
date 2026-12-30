--!strict
local Bdd = require("@verify/src/bdd")
local Verify = require("@verify/src/core")

local Cases = {}

function Cases.harness(harness: Verify.Harness, prefix: string): (name: string, run: (Verify.Context) -> ()) -> ()
	return function(name: string, run: (Verify.Context) -> ())
		harness:case(name, { id = prefix .. name, run = run })
	end
end

function Cases.bdd(
	it: (name: string, body: Bdd.Body | Bdd.CaseDefinition) -> (),
	prefix: string
): (name: string, run: Bdd.Body, id: string?) -> ()
	return function(name: string, run: Bdd.Body, id: string?)
		it(name, { id = id or (prefix .. name), run = run })
	end
end

return Cases
