--!strict

local Types = require(script.Parent.Types)

type LogLevel = Types.LogLevel
type LogEntry = Types.LogEntry
type OutputHandler = Types.OutputHandler
type ConsoleOutputConfiguration = Types.ConsoleOutputConfiguration
type MemoryOutputConfiguration = Types.MemoryOutputConfiguration

local LogLevelPriorities : { [LogLevel] : number } = {
	Debug = 1,
	Info = 2,
	Warn = 3,
	Error = 4,
	Fatal = 5,
}

local ConsoleOutputHandlerClass = {}
ConsoleOutputHandlerClass.__index = ConsoleOutputHandlerClass

type ConsoleOutputHandlerInternal = {
	Name : string,
	MinimumLevel : LogLevel?,
	UseColors : boolean,
	ShowTimestamp : boolean,
}

function ConsoleOutputHandlerClass.Write(
	self : ConsoleOutputHandlerInternal,
	entry : LogEntry,
	formattedMessage : string
) : ()
	local Level : LogLevel = entry.Level
	local OutputMessage : string = formattedMessage

	if Level == "Debug" or Level == "Info" then
		print(OutputMessage)
	elseif Level == "Warn" then
		warn(OutputMessage)
	elseif Level == "Error" or Level == "Fatal" then
		warn(string.format("[%s] %s", Level, OutputMessage))
	end
end

function ConsoleOutputHandlerClass.SetMinimumLevel(self : ConsoleOutputHandlerInternal, level : LogLevel) : ()
	self.MinimumLevel = level
end

local function CreateConsoleHandler(configuration : ConsoleOutputConfiguration?) : OutputHandler
	local Config : ConsoleOutputConfiguration = configuration or {}

	local Handler : ConsoleOutputHandlerInternal = setmetatable({
		Name = "ConsoleOutput",
		MinimumLevel = Config.MinimumLevel,
		UseColors = if Config.UseColors ~= nil then Config.UseColors else false,
		ShowTimestamp = if Config.ShowTimestamp ~= nil then Config.ShowTimestamp else true,
	}, ConsoleOutputHandlerClass) :: any

	return Handler :: any
end

local MemoryOutputHandlerClass = {}
MemoryOutputHandlerClass.__index = MemoryOutputHandlerClass

type MemoryOutputHandlerInternal = {
	Name : string,
	MinimumLevel : LogLevel?,
	MaxEntries : number,
	Entries : { LogEntry },
	FormattedEntries : { string },
}

function MemoryOutputHandlerClass.Write(
	self : MemoryOutputHandlerInternal,
	entry : LogEntry,
	formattedMessage : string
) : ()
	table.insert(self.Entries, entry)
	table.insert(self.FormattedEntries, formattedMessage)

	while #self.Entries > self.MaxEntries do
		table.remove(self.Entries, 1)
		table.remove(self.FormattedEntries, 1)
	end
end

function MemoryOutputHandlerClass.SetMinimumLevel(self : MemoryOutputHandlerInternal, level : LogLevel) : ()
	self.MinimumLevel = level
end

function MemoryOutputHandlerClass.Flush(self : MemoryOutputHandlerInternal) : ()
	self.Entries = {}
	self.FormattedEntries = {}
end

function MemoryOutputHandlerClass.GetEntries(self : MemoryOutputHandlerInternal) : { LogEntry }
	return self.Entries
end

function MemoryOutputHandlerClass.GetFormattedEntries(self : MemoryOutputHandlerInternal) : { string }
	return self.FormattedEntries
end

function MemoryOutputHandlerClass.GetEntriesByLevel(
	self : MemoryOutputHandlerInternal,
	level : LogLevel
) : { LogEntry }
	local Filtered : { LogEntry } = {}

	for _, Entry in ipairs(self.Entries) do
		if Entry.Level == level then
			table.insert(Filtered, Entry)
		end
	end

	return Filtered
end

function MemoryOutputHandlerClass.ExportAsString(
	self : MemoryOutputHandlerInternal,
	separator : string?
) : string
	local Sep : string = separator or "\n"
	return table.concat(self.FormattedEntries, Sep)
end

local function CreateMemoryHandler(configuration : MemoryOutputConfiguration?) : OutputHandler & {
	GetEntries : (self : any) -> { LogEntry },
	GetFormattedEntries : (self : any) -> { string },
	GetEntriesByLevel : (self : any, level : LogLevel) -> { LogEntry },
	ExportAsString : (self : any, separator : string?) -> string,
}
	local Config : MemoryOutputConfiguration = configuration or {}

	local Handler : MemoryOutputHandlerInternal = setmetatable({
		Name = "MemoryOutput",
		MinimumLevel = Config.MinimumLevel,
		MaxEntries = Config.MaxEntries or 1000,
		Entries = {},
		FormattedEntries = {},
	}, MemoryOutputHandlerClass) :: any

	return Handler :: any
end

local CallbackOutputHandlerClass = {}
CallbackOutputHandlerClass.__index = CallbackOutputHandlerClass

type CallbackFunction = (entry : LogEntry, formattedMessage : string) -> ()

type CallbackOutputHandlerInternal = {
	Name : string,
	MinimumLevel : LogLevel?,
	Callback : CallbackFunction,
}

function CallbackOutputHandlerClass.Write(
	self : CallbackOutputHandlerInternal,
	entry : LogEntry,
	formattedMessage : string
) : ()
	self.Callback(entry, formattedMessage)
end

function CallbackOutputHandlerClass.SetMinimumLevel(self : CallbackOutputHandlerInternal, level : LogLevel) : ()
	self.MinimumLevel = level
end

local function CreateCallbackHandler(
	callback : CallbackFunction,
	minimumLevel : LogLevel?
) : OutputHandler
	local Handler : CallbackOutputHandlerInternal = setmetatable({
		Name = "CallbackOutput",
		MinimumLevel = minimumLevel,
		Callback = callback,
	}, CallbackOutputHandlerClass) :: any

	return Handler :: any
end

local CompositeOutputHandlerClass = {}
CompositeOutputHandlerClass.__index = CompositeOutputHandlerClass

type CompositeOutputHandlerInternal = {
	Name : string,
	MinimumLevel : LogLevel?,
	Handlers : { OutputHandler },
}

function CompositeOutputHandlerClass.Write(
	self : CompositeOutputHandlerInternal,
	entry : LogEntry,
	formattedMessage : string
) : ()
	for _, Handler in ipairs(self.Handlers) do
		if Handler.MinimumLevel then
			if LogLevelPriorities[entry.Level] < LogLevelPriorities[Handler.MinimumLevel] then
				continue
			end
		end
		Handler:Write(entry, formattedMessage)
	end
end

function CompositeOutputHandlerClass.Flush(self : CompositeOutputHandlerInternal) : ()
	for _, Handler in ipairs(self.Handlers) do
		if Handler.Flush then
			Handler:Flush()
		end
	end
end

function CompositeOutputHandlerClass.Close(self : CompositeOutputHandlerInternal) : ()
	for _, Handler in ipairs(self.Handlers) do
		if Handler.Close then
			Handler:Close()
		end
	end
end

function CompositeOutputHandlerClass.SetMinimumLevel(self : CompositeOutputHandlerInternal, level : LogLevel) : ()
	self.MinimumLevel = level
end

function CompositeOutputHandlerClass.AddHandler(self : CompositeOutputHandlerInternal, handler : OutputHandler) : ()
	table.insert(self.Handlers, handler)
end

function CompositeOutputHandlerClass.RemoveHandler(
	self : CompositeOutputHandlerInternal,
	handlerName : string
) : boolean
	for i, Handler in ipairs(self.Handlers) do
		if Handler.Name == handlerName then
			table.remove(self.Handlers, i)
			return true
		end
	end
	return false
end

local function CreateCompositeHandler(
	handlers : { OutputHandler }?,
	minimumLevel : LogLevel?
) : OutputHandler & {
	AddHandler : (self : any, handler : OutputHandler) -> (),
	RemoveHandler : (self : any, handlerName : string) -> boolean,
}
	local Handler : CompositeOutputHandlerInternal = setmetatable({
		Name = "CompositeOutput",
		MinimumLevel = minimumLevel,
		Handlers = handlers or {},
	}, CompositeOutputHandlerClass) :: any

	return Handler :: any
end

local FilteredOutputHandlerClass = {}
FilteredOutputHandlerClass.__index = FilteredOutputHandlerClass

type FilterFunction = (entry : LogEntry) -> boolean

type FilteredOutputHandlerInternal = {
	Name : string,
	MinimumLevel : LogLevel?,
	InnerHandler : OutputHandler,
	Filter : FilterFunction,
}

function FilteredOutputHandlerClass.Write(
	self : FilteredOutputHandlerInternal,
	entry : LogEntry,
	formattedMessage : string
) : ()
	if self.Filter(entry) then
		self.InnerHandler:Write(entry, formattedMessage)
	end
end

function FilteredOutputHandlerClass.Flush(self : FilteredOutputHandlerInternal) : ()
	if self.InnerHandler.Flush then
		self.InnerHandler:Flush()
	end
end

function FilteredOutputHandlerClass.Close(self : FilteredOutputHandlerInternal) : ()
	if self.InnerHandler.Close then
		self.InnerHandler:Close()
	end
end

function FilteredOutputHandlerClass.SetMinimumLevel(self : FilteredOutputHandlerInternal, level : LogLevel) : ()
	self.MinimumLevel = level
end

local function CreateFilteredHandler(
	innerHandler : OutputHandler,
	filter : FilterFunction
) : OutputHandler
	local Handler : FilteredOutputHandlerInternal = setmetatable({
		Name = "FilteredOutput_" .. innerHandler.Name,
		MinimumLevel = innerHandler.MinimumLevel,
		InnerHandler = innerHandler,
		Filter = filter,
	}, FilteredOutputHandlerClass) :: any

	return Handler :: any
end

local OutputHandlers = {
	CreateConsoleHandler = CreateConsoleHandler,
	CreateMemoryHandler = CreateMemoryHandler,
	CreateCallbackHandler = CreateCallbackHandler,
	CreateCompositeHandler = CreateCompositeHandler,
	CreateFilteredHandler = CreateFilteredHandler,
}

return OutputHandlers
