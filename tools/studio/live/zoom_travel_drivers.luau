--!strict
export type State = { view: GuiObject?, content: GuiObject? }
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
export type Driver<T = LiveTest> = (T, State) -> ()
return function<T>(
	step: (string) -> string,
	press: (T, { string }, number?) -> (),
	settle: (number) -> (),
	select: (GuiObject) -> ()
): { [string]: Driver<T> }
	return {
		["zoom-gamepad"] = function(t, state)
			select(assert(state.view))
			press(t, { "ButtonR1" }, 30)
			settle(30)
			step("afterTrigger")
			press(t, { "Stick2Right" }, 30)
			step("afterStick")
			press(t, { "ButtonY" })
			settle(30)
			step("afterFit")
			press(t, { "DPadDown" })
			settle(4)
			step("afterDpadEntry")
			select(assert(state.view))
			press(t, { "ButtonA" })
			settle(4)
			step("afterAEntry")
		end,
		["travel-gamepad"] = function(t, state)
			local root = assert(assert(state.content).Parent).Parent
			local send = assert(assert(root):FindFirstChild("Send", true)) :: GuiObject
			local back = assert(assert(root):FindFirstChild("Return", true)) :: GuiObject
			select(send)
			press(t, { "ButtonA" })
			settle(40)
			step("afterSend")
			select(back)
			press(t, { "ButtonA" })
			settle(40)
			step("afterReturn")
		end,
	}
end
