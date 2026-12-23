--!strict
-- Minimal in-process signal for talking between modules.

local Signal = {}
Signal.__index = Signal

type Handler = (...any) -> ()
export type Signal = typeof(setmetatable({} :: { handlers: { Handler } }, Signal))

function Signal.new(): Signal
	return setmetatable({ handlers = {} :: { Handler } }, Signal)
end

function Signal.connect(self: Signal, handler: Handler): () -> ()
	table.insert(self.handlers, handler)
	return function()
		local index = table.find(self.handlers, handler)
		if index then
			table.remove(self.handlers, index)
		end
	end
end

function Signal.fire(self: Signal, ...: any)
	for _, handler in table.clone(self.handlers) do
		task.spawn(handler, ...)
	end
end

return Signal
