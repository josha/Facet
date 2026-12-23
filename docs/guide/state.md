# Client and server

Keep domain authority on the server. Clients display replicated state and request commands; the server validates identity, authorization, prices, inventory, and rate limits on every request.

## Pending requests

Separate confirmed value, edit in progress, and command status. Match each response to its request ID so stale replies cannot overwrite newer edits.

```luau
local balance = Compose.cell(0)
local pending = Compose.cell(false)
local errorMessage = Compose.cell("")
local sequence = 0
local latest = 0

local function Purchase()
    runtime.connect(reply, "OnClientEvent", function(requestId, response)
        if requestId ~= latest then return end
        pending:set(false)
        if response.ok then
            balance:set(response.balance)
            errorMessage:set("")
        else
            errorMessage:set(response.message)
        end
    end)
    return UI.VStack {
        gap = "s",
        UI.Button {
            label = "Purchase",
            busy = pending,
            onActivate = function()
                sequence += 1
                latest = sequence
                pending:set(true)
                request:FireServer(latest, productId)
            end,
        },
        UI.Text { text = errorMessage },
    }
end
```

`request` and `reply` are game-owned RemoteEvents; the server looks up `productId` in its own catalog. Time out lost responses, and store pending state outside the screen if it must survive navigation.

## Optimistic edits

Define a rejection path:

1. Keep the last confirmed model.
2. Show the pending state.
3. Reconcile from the server response.

Never grant inventory or currency when a button animation finishes.
