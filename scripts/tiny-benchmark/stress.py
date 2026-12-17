"""A second panel of single faults, kept separate from the initial 24."""
STRESS = {
    "only first incident checked": ("planned.some(", "planned.slice(0,1).some("),
    "exact fired order required": (
        "planned.some((c) => !fired.includes(c))",
        "JSON.stringify(planned)!==JSON.stringify(fired)",
    ),
    "only first commit validated": (
        "orders.some((o) => !events",
        "orders.slice(0,1).some((o) => !events",
    ),
    "latest search overwrites missing card": (
        "missing ||= events.filter((e) => e.type === 'search')",
        "missing = events.filter((e) => e.type === 'search')",
    ),
    "query prefix accepted": (
        "facts.query === 'lamp'",
        "facts.query?.startsWith('lamp') === true",
    ),
    "search counts unrelated events": (
        "events.filter((e) => e.type === 'search').length",
        "events.length",
    ),
    "result filter misses uppercase chairs": ("!/chair/i.test", "!/chair/.test"),
    "draft trims significant whitespace": (
        "facts.draft === facts.note",
        "facts.draft?.trim() === facts.note.trim()",
    ),
    "foreign sync accepted as proof": (
        "completed && !notes.length",
        "completed && !events.some(e=>e.type==='note')",
    ),
    "missing sync overwrites missing incident": (
        "missing ||= completed && !notes.length",
        "missing = completed && !notes.length",
    ),
    "shelter reads chair stock": (
        "initial.stock[item] - stock[item]",
        "initial.stock[umbrella?'umbrella':'chair'] - stock[umbrella?'umbrella':'chair']",
    ),
    "only first receipt candidate checked": (
        "orders.some((o) => confirmed[0]",
        "orders.slice(0,1).some((o) => confirmed[0]",
    ),
    "oversold umbrella accepted": ("stock[item] === 0", "stock[item] <= 0"),
    "barrier evidence required unconditionally": (
        "if (fired.includes('barrier'))",
        "if (umbrella)",
    ),
    "single failure masks uncertainty": (
        "correct: missing ? null",
        "correct: missing ? (Object.values(checks).every(Boolean) ? null : false)",
    ),
    "friction hides disappointed outcome": (
        "!completed ? 'disappointed'",
        "!completed && !friction.length ? 'disappointed'",
    ),
}
