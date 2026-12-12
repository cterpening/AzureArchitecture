"""Choose an authorized agent from scored utterances and bound read-only inference retries."""

from dataclasses import dataclass
import re


class Unavailable(RuntimeError):
    pass


class NoMatch(ValueError):
    pass


IDENTIFIER = re.compile(r"[a-z][a-z0-9-]{1,62}")


def registry(definitions):
    entries = {}
    for entry in definitions:
        key = entry["id"]
        if (
            not IDENTIFIER.fullmatch(key)
            or not IDENTIFIER.fullmatch(entry["capability"])
            or key in entries
        ):
            raise ValueError("Invalid or duplicate registry identifier.")
        if (
            not entry["model"]
            or not entry["instructions"]
            or not entry["examples"]
            or not all(isinstance(s, str) and s.strip() for s in entry["examples"])
        ):
            raise ValueError(
                "Every registration requires its deployment, instructions and sample utterances."
            )
        if len(set(entry["examples"])) != len(entry["examples"]):
            raise ValueError("Duplicate utterance in agent registration.")
        entries[key] = entry
    return entries


@dataclass
class Router:
    agents: dict
    search: object
    model: object
    memory: object
    shortlist_size: int = 4
    attempt_limit: int = 2

    def answer(self, subject, conversation, capability, query):
        if not IDENTIFIER.fullmatch(capability) or not any(
            e["capability"] == capability for e in self.agents.values()
        ):
            raise NoMatch("No registered agent has this capability.")
        history = self.memory.read(subject, conversation)
        vector = self.model.embed(query)
        hits = self.search.find(capability, vector, self.shortlist_size * 3)
        scores = {}
        for key, score in hits:
            entry = self.agents.get(key)
            if entry and entry["capability"] == capability and 0.45 <= score <= 1:
                scores[key] = max(score, scores.get(key, 0))
        eligible = sorted(scores, key=lambda key: (-scores[key], key))[
            : self.shortlist_size
        ]
        if not eligible:
            raise NoMatch("No matching registered agent.")
        best = eligible[0]
        direct = scores[best] >= 0.86 and (
            len(eligible) == 1 or scores[best] - scores[eligible[1]] >= 0.06
        )
        if not direct:
            choice = self.model.select(
                query, history, [self.agents[k] for k in eligible]
            )
            if choice not in eligible:
                raise NoMatch("The selector did not choose an eligible agent.")
            eligible.remove(choice)
            eligible.insert(0, choice)
        for attempt, key in enumerate(eligible[: self.attempt_limit], 1):
            try:
                answer = self.model.invoke(self.agents[key], query, history)
            except Unavailable:
                continue
            if not isinstance(answer, str) or not answer.strip():
                raise ValueError("Agent returned an empty answer.")
            self.memory.append(subject, conversation, query, answer)
            return {
                "agent": key,
                "answer": answer,
                "attempts": attempt,
                "selection": "direct" if direct else "shortlist",
            }
        raise Unavailable("The eligible agents did not answer within the retry limit.")
