--!strict

export type LogLevel = "Debug" | "Info" | "Warn" | "Error" | "Fatal"

export type LogLevelPriority = {
	Debug : 1,
	Info : 2,
	Warn : 3,
	Error : 4,
	Fatal : 5,
}

export type BaseMetadata = { [string] : any }

export type LogEntry<Metadata = BaseMetadata> = {
	Level : LogLevel,
	Message : string,
	Timestamp : number,
	FormattedTimestamp : string,
	LoggerName : string,
	Metadata : Metadata?,
	StackTrace : string?,
	SourceFile : string?,
	SourceLine : number?,
}

export type UntypedLogEntry = LogEntry<BaseMetadata>

export type OperationResult<Value> =
	{
		Success : true,
		Value : Value,
		ErrorMessage : nil,
	}
	| {
		Success : false,
		Value : nil,
		ErrorMessage : string,
	}

export type FormatOptions<Metadata = BaseMetadata> = {
	IncludeTimestamp : boolean?,
	IncludeLoggerName : boolean?,
	IncludeLevel : boolean?,
	IncludeMetadata : boolean?,
	IncludeStackTrace : boolean?,
	IncludeSourceLocation : boolean?,
	TimestampFormat : string?,
	Separator : string?,
	MetadataSerializer : ((metadata : Metadata) -> string)?,
}

export type OutputHandler<Config = {}> = {
	Name : string,
	Config : Config?,
	MinimumLevel : LogLevel?,
	Write : (self : OutputHandler<Config>, entry : UntypedLogEntry, formattedMessage : string) -> (),
	Flush : ((self : OutputHandler<Config>) -> ())?,
	Close : ((self : OutputHandler<Config>) -> ())?,
	SetMinimumLevel : ((self : OutputHandler<Config>, level : LogLevel) -> ())?,
}

export type UntypedOutputHandler = OutputHandler<any>

export type ConsoleOutputConfiguration = {
	UseColors : boolean?,
	MinimumLevel : LogLevel?,
	ShowTimestamp : boolean?,
}

export type MemoryOutputConfiguration = {
	MaxEntries : number?,
	MinimumLevel : LogLevel?,
}

export type FileOutputConfiguration = {
	FilePath : string,
	MinimumLevel : LogLevel?,
	MaxFileSizeBytes : number?,
	EnableRotation : boolean?,
	MaxRotatedFiles : number?,
}

export type WebhookOutputConfiguration = {
	WebhookUrl : string,
	MinimumLevel : LogLevel?,
	BatchSize : number?,
	FlushIntervalSeconds : number?,
	IncludeMetadata : boolean?,
}

export type OutputCallback<Returns...> = (
	entry : UntypedLogEntry,
	formattedMessage : string
) -> Returns...

export type VoidOutputCallback = OutputCallback<()>

export type LogFilter<Metadata = BaseMetadata> = (entry : LogEntry<Metadata>) -> boolean

export type LogEnricher<Metadata = BaseMetadata> = (entry : LogEntry<Metadata>) -> LogEntry<Metadata>

export type LoggerConfiguration<Metadata = BaseMetadata> = {
	Name : string?,
	MinimumLevel : LogLevel?,
	FormatOptions : FormatOptions<Metadata>?,
	OutputHandlers : { UntypedOutputHandler }?,
	EnableStackTrace : boolean?,
	EnableSourceLocation : boolean?,
}

export type TypedLogger<Metadata = BaseMetadata> = {
	Name : string,
	MinimumLevel : LogLevel,
	FormatOptions : FormatOptions<Metadata>,

	Log : (self : TypedLogger<Metadata>, level : LogLevel, message : string, metadata : Metadata?) -> (),
	Debug : (self : TypedLogger<Metadata>, message : string, metadata : Metadata?) -> (),
	Info : (self : TypedLogger<Metadata>, message : string, metadata : Metadata?) -> (),
	Warn : (self : TypedLogger<Metadata>, message : string, metadata : Metadata?) -> (),
	Error : (self : TypedLogger<Metadata>, message : string, metadata : Metadata?) -> (),
	Fatal : (self : TypedLogger<Metadata>, message : string, metadata : Metadata?) -> (),

	SetMinimumLevel : (self : TypedLogger<Metadata>, level : LogLevel) -> (),
	AddOutputHandler : (self : TypedLogger<Metadata>, handler : UntypedOutputHandler) -> (),
	RemoveOutputHandler : (self : TypedLogger<Metadata>, handlerName : string) -> boolean,
	AddFilter : (self : TypedLogger<Metadata>, filter : LogFilter<Metadata>) -> (),
	AddEnricher : (self : TypedLogger<Metadata>, enricher : LogEnricher<Metadata>) -> (),

	CreateChildLogger : (self : TypedLogger<Metadata>, name : string) -> TypedLogger<Metadata>,

	GetLogHistory : (self : TypedLogger<Metadata>) -> { LogEntry<Metadata> },
	ClearLogHistory : (self : TypedLogger<Metadata>) -> (),
	Flush : (self : TypedLogger<Metadata>) -> (),
}

export type Logger = TypedLogger<BaseMetadata>

export type LoggerStatistics = {
	TotalLogsProcessed : number,
	LogsByLevel : { [LogLevel] : number },
	FilteredLogs : number,
	LastLogTimestamp : number?,
	UptimeSeconds : number,
}

export type LoggerRegistry = {
	GetLogger : (self : LoggerRegistry, name : string) -> Logger,
	RegisterLogger : (self : LoggerRegistry, logger : Logger) -> (),
	UnregisterLogger : (self : LoggerRegistry, name : string) -> boolean,
	GetAllLoggers : (self : LoggerRegistry) -> { [string] : Logger },
	SetGlobalMinimumLevel : (self : LoggerRegistry, level : LogLevel) -> (),
	GetStatistics : (self : LoggerRegistry) -> LoggerStatistics,
}

export type DeepPartial<T> = {
	[string] : any,
}

export type KeyValuePair<Key, Value> = {
	Key : Key,
	Value : Value,
}

return {
	Priorities = {
		Debug = 1,
		Info = 2,
		Warn = 3,
		Error = 4,
		Fatal = 5,
	} :: LogLevelPriority,
}
