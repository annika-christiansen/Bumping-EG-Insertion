# Code used to generate the TikZ code for wiring diagrams
class CodeContext:
    def __init__(self, indent_level, indentation_char):
        self.indent_level = indent_level
        self.indentation_char = indentation_char

    def incr_indent_and_copy(self):
        return CodeContext(self.indent_level+1, self.indentation_char)

class Code:
    def __init__(self, ctxt):
        self.code = []
        self.ctxt = ctxt

    def add_line(self, line, add_semi=True):
        self.code.append(self.ctxt.indentation_char*self.ctxt.indent_level + line + (';' if add_semi else ''))

    def code_string(self):
        return '\n'.join(self.code)

    def append(self, other_code):
        self.code += other_code.code

def _normalize_args(args):
    """
    Normalizes TikZ option arguments to a list of strings

    :param args: None, a single string, or an iterable of strings
    :returns: list of strings
    """
    if args is None:
        return []
    if isinstance(args, str):
        return [args]
    return list(args)

class TikZInstruction:
    def generate_code(self, ctxt):
        raise NotImplementedError

class TikZNode(TikZInstruction):
    def __init__(self, coords, name=None, content='', args=None):
        self.coords = coords
        self.name = name
        self.content = content
        self.args = _normalize_args(args)

    def generate_code(self, ctxt):
        code = Code(ctxt)
        line = f'\\node[{",".join(self.args)}] '
        if self.name is not None:
            line += f'({self.name}) '
        line += f'at ({self.coords[0]}, {self.coords[1]}) '
        line += '{' + str(self.content) + '}'
        code.add_line(line)
        return code

class TikZDraw(TikZInstruction):
    def __init__(self, nodes, args=None):
        self.nodes = nodes
        self.args = _normalize_args(args)

    def generate_code(self, ctxt):
        code = Code(ctxt)
        parts = []
        for node in self.nodes:
            if isinstance(node, TikZNode):
                if node.name is None:
                    raise ValueError('A TikZNode used in a path needs a name')
                parts.append(f'({node.name})')
            else:
                parts.append(f'({node[0]}, {node[1]})')
        code.add_line(f'\\draw[{",".join(self.args)}] ' + ' -- '.join(parts))
        return code

class TikZPicture(TikZInstruction):
    def __init__(self, children, style=None):
        self.children = children
        self.style = _normalize_args(style)

    def generate_code(self, ctxt):
        code = Code(ctxt)
        opts = f'[{", ".join(self.style)}]' if self.style else ''
        code.add_line('\\begin{tikzpicture}' + opts, add_semi=False)
        for child in self.children:
            code.append(child.generate_code(ctxt.incr_indent_and_copy()))
        code.add_line('\\end{tikzpicture}', add_semi=False)
        return code
