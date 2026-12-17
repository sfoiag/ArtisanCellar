--!strict
-- Eticheta aurie [PATRON] din chat. Atributul e pus de server, deci nu poate fi falsificat pentru altii.
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local ChatController = {}

function ChatController.prefix(p: Player?, prefix: string): string?
	if p and p:GetAttribute("Pass_VIP_Patron") == true then
		return `<font color="#FFC94D"><b>[PATRON]</b></font> {prefix}`
	end
	return nil
end

function ChatController.Start()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties?
		local source = message.TextSource
		local text = ChatController.prefix(if source then Players:GetPlayerByUserId(source.UserId) else nil, message.PrefixText)
		if not text then
			return nil
		end
		local props = Instance.new("TextChatMessageProperties")
		props.PrefixText = text
		return props
	end
end

return ChatController
