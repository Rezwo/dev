--!strict

local Types = require(script.Parent.Types)

type LogLevel = Types.LogLevel
type BaseMetadata = Types.BaseMetadata
type LogEntry<M> = Types.LogEntry<M>
type UntypedLogEntry = Types.UntypedLogEntry
type FormatOptions<M> = Types.FormatOptions<M>
type LoggerConfiguration<M> = Types.LoggerConfiguration<M>
type OutputHandler<C> = Types.OutputHandler<C>
type UntypedOutputHandler = Types.UntypedOutputHandler
type LogFilter<M> = Types.LogFilter<M>
type LogEnricher<M> = Types.LogEnricher<M>
type TypedLogger<M> = Types.TypedLogger<M>
type Logger = Types.Logger
type OperationResult<V> = Types.OperationResult<V>
type LogLevelPriority = Types.LogLevelPriority

local LogLevelPriorities : LogLevelPriority = {
	Debug = 1,
	Info = 2,
	Warn = 3,
	Error = 4,
	Fatal = 5,
}

local DefaultFormatOptions : FormatOptions<BaseMetadata> = {
	IncludeTimestamp = true,
	IncludeLoggerName = true,
	IncludeLevel = true,
	IncludeMetadata = true,
	IncludeStackTrace = false,
	IncludeSourceLocation = false,
	TimestampFormat = "%Y-%m-%d %H:%M:%S",
	Separator = " | ",
}

local LogLevelColors : { [LogLevel] : string } = {
	Debug = "\27[36m",
	Info = "\27[32m",
	Warn = "\27[33m",
	Error = "\27[31m",
	Fatal = "\27[35m",
}

local ColorReset : string = "\27[0m"

local function FormatTimestamp(timestamp : number, formatString : string?) : string
	local Format : string = formatString or "%Y-%m-%d %H:%M:%S"
	return os.date(Format, timestamp) :: string
end

local function DeepCloneTable<T>(original : T) : T
	if type(original) ~= "table" then
		return original
	end

	local Clone = {} :: { [any] : any }
	for Key, Value in pairs(original :: any) do
		if type(Value) == "table" then
			Clone[Key] = DeepCloneTable(Value)
		else
			Clone[Key] = Value
		end
	end

	return Clone :: T
end

local function SerializeMetadata(metadata : BaseMetadata) : string
	local Parts : { string } = {}

	for Key, Value in pairs(metadata) do
		local SerializedValue : string

		if type(Value) == "table" then
			local TableParts : { string } = {}
			for InnerKey, InnerValue in pairs(Value) do
				table.insert(TableParts, string.format("%s=%s", tostring(InnerKey), tostring(InnerValue)))
			end
			SerializedValue = "{" .. table.concat(TableParts, ", ") .. "}"
		else
			SerializedValue = tostring(Value)
		end

		table.insert(Parts, string.format("%s=%s", Key, SerializedValue))
	end

	return "[" .. table.concat(Parts, ", ") .. "]"
end

local function GetSourceLocation(stackLevel : number) : (string?, number?)
	local StackInfo : string? = debug.traceback("", stackLevel + 1)

	if not StackInfo then
		return nil, nil
	end

	local SourceFile : string?
	local SourceLine : number?

	for Line in string.gmatch(StackInfo, "[^\n]+") do
		local File, LineNumber = string.match(Line, "([^:]+):(%d+)")
		if File and LineNumber and not string.find(File, "Logger") then
			SourceFile = File
			SourceLine = tonumber(LineNumber)
			break
		end
	end

	return SourceFile, SourceLine
end

local function MergeFormatOptions<Metadata>(
	base : FormatOptions<Metadata>,
	overrides : FormatOptions<Metadata>?
) : FormatOptions<Metadata>
	if not overrides then
		return DeepCloneTable(base)
	end

	local Merged = DeepCloneTable(base)

	for Key, Value in pairs(overrides :: any) do
		(Merged :: any)[Key] = Value
	end

	return Merged
end

local LoggerClass = {}
LoggerClass.__index = LoggerClass

type LoggerInternal<M = BaseMetadata> = {
	Name : string,
	MinimumLevel : LogLevel,
	FormatOptions : FormatOptions<M>,
	OutputHandlers : { UntypedOutputHandler },
	Filters : { LogFilter<M> },
	Enrichers : { LogEnricher<M> },
	LogHistory : { LogEntry<M> },
	EnableStackTrace : boolean,
	EnableSourceLocation : boolean,
	ParentLogger : LoggerInternal<M>?,
	CreationTime : number,
}

local function CreateLogEntry<M>(
	self : LoggerInternal<M>,
	level : LogLevel,
	message : string,
	metadata : M?
) : LogEntry<M>
	local CurrentTime : number = os.time()

	local Entry : LogEntry<M> = {
		Level = level,
		Message = message,
		Timestamp = CurrentTime,
		FormattedTimestamp = FormatTimestamp(CurrentTime, self.FormatOptions.TimestampFormat),
		LoggerName = self.Name,
		Metadata = if metadata then DeepCloneTable(metadata) else nil,
	}

	if self.EnableStackTrace and (level == "Error" or level == "Fatal") then
		Entry.StackTrace = debug.traceback("", 4)
	end

	if self.EnableSourceLocation then
		local SourceFile, SourceLine = GetSourceLocation(4)
		Entry.SourceFile = SourceFile
		Entry.SourceLine = SourceLine
	end

	return Entry
end

local function FormatLogEntry<M>(entry : LogEntry<M>, options : FormatOptions<M>) : string
	local Parts : { string } = {}
	local Separator : string = options.Separator or " | "

	if options.IncludeTimestamp then
		table.insert(Parts, entry.FormattedTimestamp)
	end

	if options.IncludeLevel then
		table.insert(Parts, string.format("[%s]", entry.Level))
	end

	if options.IncludeLoggerName then
		table.insert(Parts, string.format("<%s>", entry.LoggerName))
	end

	if options.IncludeSourceLocation and entry.SourceFile then
		table.insert(Parts, string.format("(%s:%d)", entry.SourceFile, entry.SourceLine or 0))
	end

	table.insert(Parts, entry.Message)

	if options.IncludeMetadata and entry.Metadata then
		local Serializer = options.MetadataSerializer or SerializeMetadata
		table.insert(Parts, Serializer(entry.Metadata))
	end

	local FormattedMessage : string = table.concat(Parts, Separator)

	if options.IncludeStackTrace and entry.StackTrace then
		FormattedMessage = FormattedMessage .. "\n" .. entry.StackTrace
	end

	return FormattedMessage
end

local function ShouldProcessEntry<M>(self : LoggerInternal<M>, entry : LogEntry<M>) : boolean
	if LogLevelPriorities[entry.Level] < LogLevelPriorities[self.MinimumLevel] then
		return false
	end

	for _, Filter in ipairs(self.Filters) do
		if not Filter(entry) then
			return false
		end
	end

	return true
end

local function ApplyEnrichers<M>(self : LoggerInternal<M>, entry : LogEntry<M>) : LogEntry<M>
	local EnrichedEntry : LogEntry<M> = entry

	for _, Enricher in ipairs(self.Enrichers) do
		EnrichedEntry = Enricher(EnrichedEntry)
	end

	return EnrichedEntry
end

local function ProcessLogEntry<M>(self : LoggerInternal<M>, entry : LogEntry<M>) : ()
	if not ShouldProcessEntry(self, entry) then
		return
	end

	local EnrichedEntry : LogEntry<M> = ApplyEnrichers(self, entry)
	local FormattedMessage : string = FormatLogEntry(EnrichedEntry, self.FormatOptions)

	table.insert(self.LogHistory, EnrichedEntry)

	local UntypedEntry : UntypedLogEntry = EnrichedEntry :: any
	for _, Handler in ipairs(self.OutputHandlers) do
		if Handler.MinimumLevel then
			if LogLevelPriorities[UntypedEntry.Level] < LogLevelPriorities[Handler.MinimumLevel] then
				continue
			end
		end
		Handler:Write(UntypedEntry, FormattedMessage)
	end
end

function LoggerClass.Log<M>(self : LoggerInternal<M>, level : LogLevel, message : string, metadata : M?) : ()
	ProcessLogEntry(self, CreateLogEntry(self, level, message, metadata))
end

function LoggerClass.Debug<M>(self : LoggerInternal<M>, message : string, metadata : M?) : ()
	self:Log("Debug", message, metadata)
end

function LoggerClass.Info<M>(self : LoggerInternal<M>, message : string, metadata : M?) : ()
	self:Log("Info", message, metadata)
end

function LoggerClass.Warn<M>(self : LoggerInternal<M>, message : string, metadata : M?) : ()
	self:Log("Warn", message, metadata)
end

function LoggerClass.Error<M>(self : LoggerInternal<M>, message : string, metadata : M?) : ()
	self:Log("Error", message, metadata)
end

function LoggerClass.Fatal<M>(self : LoggerInternal<M>, message : string, metadata : M?) : ()
	self:Log("Fatal", message, metadata)
end

function LoggerClass.SetMinimumLevel<M>(self : LoggerInternal<M>, level : LogLevel) : ()
	self.MinimumLevel = level
end

function LoggerClass.AddOutputHandler<M>(self : LoggerInternal<M>, handler : UntypedOutputHandler) : ()
	table.insert(self.OutputHandlers, handler)
end

function LoggerClass.RemoveOutputHandler<M>(self : LoggerInternal<M>, handlerName : string) : boolean
	for i, Handler in ipairs(self.OutputHandlers) do
		if Handler.Name == handlerName then
			table.remove(self.OutputHandlers, i)
			return true
		end
	end
	return false
end

function LoggerClass.AddFilter<M>(self : LoggerInternal<M>, filter : LogFilter<M>) : ()
	table.insert(self.Filters, filter)
end

function LoggerClass.AddEnricher<M>(self : LoggerInternal<M>, enricher : LogEnricher<M>) : ()
	table.insert(self.Enrichers, enricher)
end

function LoggerClass.CreateChildLogger<M>(self : LoggerInternal<M>, name : string) : LoggerInternal<M>
	return setmetatable({
		Name = self.Name .. "." .. name,
		MinimumLevel = self.MinimumLevel,
		FormatOptions = DeepCloneTable(self.FormatOptions),
		OutputHandlers = self.OutputHandlers,
		Filters = {},
		Enrichers = {},
		LogHistory = {},
		EnableStackTrace = self.EnableStackTrace,
		EnableSourceLocation = self.EnableSourceLocation,
		ParentLogger = self,
		CreationTime = os.time(),
	}, LoggerClass) :: any
end

function LoggerClass.GetLogHistory<M>(self : LoggerInternal<M>) : { LogEntry<M> }
	return DeepCloneTable(self.LogHistory)
end

function LoggerClass.ClearLogHistory<M>(self : LoggerInternal<M>) : ()
	self.LogHistory = {}
end

function LoggerClass.Flush<M>(self : LoggerInternal<M>) : ()
	for _, Handler in ipairs(self.OutputHandlers) do
		if Handler.Flush then
			Handler:Flush()
		end
	end
end

local Logger = {}

function Logger.new<M>(configuration : LoggerConfiguration<M>?) : LoggerInternal<M>
	local Config : LoggerConfiguration<M> = configuration or {} :: any

	return setmetatable({
		Name = Config.Name or "Default",
		MinimumLevel = Config.MinimumLevel or "Debug",
		FormatOptions = MergeFormatOptions(DefaultFormatOptions :: any, Config.FormatOptions),
		OutputHandlers = Config.OutputHandlers or {},
		Filters = {},
		Enrichers = {},
		LogHistory = {},
		EnableStackTrace = if Config.EnableStackTrace ~= nil then Config.EnableStackTrace else false,
		EnableSourceLocation = if Config.EnableSourceLocation ~= nil then Config.EnableSourceLocation else false,
		ParentLogger = nil,
		CreationTime = os.time(),
	}, LoggerClass) :: any
end

function Logger.GetLogLevels() : LogLevelPriority
	return DeepCloneTable(LogLevelPriorities)
end

function Logger.GetDefaultFormatOptions() : FormatOptions<BaseMetadata>
	return DeepCloneTable(DefaultFormatOptions)
end

Logger.FormatTimestamp = FormatTimestamp
Logger.SerializeMetadata = SerializeMetadata

return Logger
