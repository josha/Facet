--!strict

type Consumer = typeof(require("../../tools/facet/lib/consumer_types"))

return function(_consumer: Consumer)
	error("The consumer probe needs the test loader")
end
