--!strict

local Types = require(script.Types)
local Logger = require(script.Logger)
local OutputHandlers = require(script.OutputHandlers)

export type LogLevel = Types.LogLevel
export type LogMetadata = Types.LogMetadata
export type LogEntry = Types.LogEntry
export type FormatOptions = Types.FormatOptions
export type LoggerConfiguration = Types.LoggerConfiguration
export type OutputHandler = Types.OutputHandler
export type LogFilter = Types.LogFilter
export type LogEnricher = Types.LogEnricher
export type Logger = Types.Logger

return {
    Logger = Logger,
    OutputHandlers = OutputHandlers,
    Types = Types,
    
    Version = "1.0.0",
    
    new = Logger.new,
    CreateConsoleHandler = OutputHandlers.CreateConsoleHandler,
    CreateMemoryHandler = OutputHandlers.CreateMemoryHandler,
    CreateCallbackHandler = OutputHandlers.CreateCallbackHandler,
    CreateCompositeHandler = OutputHandlers.CreateCompositeHandler,
    CreateFilteredHandler = OutputHandlers.CreateFilteredHandler,
}