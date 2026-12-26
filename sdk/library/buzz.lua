---@meta
---API 5 guest bindings. Point LuaLS workspace.library at the sdk/library folder.
---@class BuzzMenuItem
---@field id string
---@field title string
---@field description? string
---@field plan? string[]
---@field onSelect? fun(...)
---@class BuzzContext
---@field apiVersion integer
---@field id string
Buzz = {
    menu = {}, settings = {}, storage = {}, players = {}, scoring = {}, input = {},
    rounds = {}, playlists = {}, questions = {}, ui = {}, timers = {}, animation = {},
    scene = {}, audio = {}, host = {}, hook = {}
}
---@param event string
---@param callback function
function Buzz.on(event,callback) end
function Buzz.log(message) end
function Buzz.include(path) end
function Buzz.setting(key) end
function Buzz.hook.before(target,callback) end
function Buzz.hook.after(target,callback) end
function Buzz.hook.modifyArgs(target,callback) end
function Buzz.hook.modifyReturn(target,callback) end
function Buzz.hook.around(target,callback) end
function Buzz.hook.replace(target,callback) end
---@param item BuzzMenuItem
function Buzz.menu.register(item) end
---@return string[]
function Buzz.playlists.plan(plan4,name4,plan8,name8) end
function Buzz.settings.get(key) end
function Buzz.settings.choice(key,values,default) end
---@return string?
function Buzz.storage.get(key,fallback) end
function Buzz.storage.set(key,value) end
function Buzz.storage.is(key,value) end
function Buzz.storage.reset(key) end
---@return integer[]
function Buzz.players.list() end
---@return boolean
function Buzz.input.pressed(player,button) end
---@return fun(player:integer,button:integer):boolean
function Buzz.input.edges() end
function Buzz.scoring.total(player) end
function Buzz.scoring.award(player,points) end
function Buzz.rounds.start(provider,...) end
function Buzz.questions.current() end
function Buzz.questions.filter(items,predicate) end
function Buzz.timers.start(seconds) end
function Buzz.timers.update(seconds) end
function Buzz.timers.stop() end
function Buzz.ui.question(title,answers) end
function Buzz.ui.withdraw(count) end
function Buzz.ui.result(player,correct) end
function Buzz.scene.draw(operation,...) end
function Buzz.animation.play(model,animation) end
function Buzz.animation.duration(animation) end
function Buzz.audio.play(kind,...) end
function Buzz.host.reaction(language,event) end

---@class StudioField
---@field id string
---@field label string
---@field kind 'file'|'disc'|'choice'|'check'|'text'
---@field options? string
---@field default? string
---@class StudioTool
---@field sources StudioField[]
---@field build fun(inputs:table<string,string>):string
Studio = {tools={}}
---@param spec StudioTool
---@return StudioTool
function Studio.tools.register(spec) end
---@type boolean
Studio.hasPrevious = false
function Studio.include(path) end
---@return string
function Studio.file(handle,sha256) end
---@return string?
function Studio.read(handle,archive,member) end
---@return string[]
function Studio.members(handle,archive) end
function Studio.write(archive,member,bytes) end
---@class QuestionOptions
---@field type string
---@field fields string JSON object
---@field mask? integer Answer bits 1,2,4,8
---@param options? QuestionOptions
function Studio.question(text,answers,correct,language,topic,options) end
function Studio.print(text) end
function Studio.json(bytes) end
function Studio.inflate(bytes) end
function Studio.sha1(bytes) end

---API 6 build only. Executes a packaged converter in a fresh instance.
---@param path string
---@param input string
---@return string
function Studio.wasm(path,input) end
---@param block string
---@return string
function Studio.inflateRaw(block) end
---@param block string
---@return string
function Studio.deflateRaw(block) end

---Optional API 6 preview. Emit one selectable item with local preview pixels.
---@param id string
---@param available boolean
---@param installed boolean
---@param rgba? string 64x64 RGBA8
---@param sourceLabel? string
function Studio.item(id,available,installed,rgba,sourceLabel) end

---Optional API 6 build progress. Check for this function on older hosts.
---@param label string
---@param done integer
---@param total integer
function Studio.progress(label,done,total) end
