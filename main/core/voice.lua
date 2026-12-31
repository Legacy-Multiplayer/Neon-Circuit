-- Voice chat through the official Addon-Voice: hold B to talk. Everybody in the same dimension hears each other at the
-- same volume:
-- the people in one race, or the people in the city. The game itself draws the microphone icon.
local Voice = {}
local channel = -1

function Voice.start()
    channel = createVoiceChannel("Neon Circuit")
    if not isVoiceChannelValid(channel) then return print("[Neon] No voice chat: the channel could not be made") end
    setVoiceChannelMode(channel, VOICE_MODE.GLOBAL)
end
function Voice.join(id)
    if not isVoiceChannelValid(channel) then return end
    if not attachPlayerToVoiceChannel(id, channel) then return print("[Neon] No voice chat for player " .. id) end
    setVoiceActivationForPlayer(id, VKEY_B)
end
return Voice
