def terminal(theme):
    """Reuse the app palette and let the CLI derive diff, hover and search tints."""
    mode = theme["mode"]
    ink = theme["seeds"]
    syntax = theme["syntax"]
    return {
        "name": f"{theme['label']} {mode.title()}",
        "base": mode,
        "paintScreen": False,
        "colors": {
            "bg": ink["background"],
            "fg": ink["foreground"],
            "accent": ink["link"],
            "border": syntax["comment"],
            "userFg": ink["link"],
            "agentFg": ink["success"],
            "addFg": syntax["inserted"],
            "removeFg": syntax["deleted"],
            "lineNumFg": syntax["comment"],
            "toolFg": syntax["number"],
            "taskFg": syntax["function"],
            "errorFg": ink["error"],
            "warningFg": ink["warning"],
            "linkFg": ink["link"],
            "mutedFg": syntax["punctuation"],
            "dimFg": syntax["comment"],
        },
        "code": {
            "keyword": syntax["keyword"],
            "string": syntax["string"],
            "comment": syntax["comment"],
            "number": syntax["number"],
            "type": syntax["className"],
            "func": syntax["function"],
            "atom": syntax["constant"],
            "variable": syntax["variable"],
            "builtin": syntax["builtin"],
            "operator": syntax["operator"],
            "meta": syntax["attrName"],
            "property": syntax["property"],
            "tag": syntax["tag"],
        },
    }
