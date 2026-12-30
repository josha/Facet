--!strict
local Verify = require("@verify/src/core")
local Rule = require("./rule")

local Selftest = {}

function Selftest.cases(harness: Verify.Harness, prefix: string): (name: string, run: (Verify.Context) -> ()) -> ()
	return function(name: string, run: (Verify.Context) -> ())
		harness:case(prefix .. name, { id = prefix .. name, run = run })
	end
end

function Selftest.expectContains(findings: { string }, fragment: string)
	Verify.expect(Rule.contains(findings, fragment))
		:toBeTrueWith(`expected a finding with '{fragment}', got {Rule.describe(findings)}`)
end

return Selftest
