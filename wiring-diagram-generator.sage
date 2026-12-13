import matplotlib.pyplot as plt

load('tikz-generator.sage')

def is_reduced(word):
    """
    Checks if word is reduced

    A word is reduced iff applying each simple transposition (on the right) increases the
    length of the permutation, i.e. iff we never swap an already-inverted pair.

    :param word: list of positive integers
    :returns: True if reduced else False
    """
    perm = list(range(max(word, default=0) + 1))
    for s in word:
        if perm[s-1] > perm[s]:
            return False
        perm[s-1], perm[s] = perm[s], perm[s-1]
    return True

def compute_wire_paths(word, n):
    """
    Traces each wire through the wiring diagram of word on n wires

    :param word: list of positive integers, each less than n
    :param n: number of wires
    :returns: (paths, final) where paths[w-1] is the list of 0-indexed heights of wire w
              after each letter (starting with its initial height), and final[k] is the
              wire at 0-indexed height k after the whole word
    """
    at = list(range(1, n + 1))       # at[k] = wire at height k
    pos = list(range(n))             # pos[w-1] = height of wire w
    paths = [[k] for k in range(n)]
    for s in word:
        a, b = at[s-1], at[s]
        at[s-1], at[s] = b, a
        pos[a-1], pos[b-1] = s, s - 1
        for w in range(n):
            paths[w].append(pos[w])
    return paths, at

def compute_crossings(word):
    """
    Computes crossings due to word

    :param word: word to compute crossings for
    :returns: list whose ith index is a two-element frozenset consisting of the wires
              crossed by the ith element of the word
    """
    crossings = []
    wires = list(range(1, max(word, default=0) + 2))
    for s in word:
        wires[s-1], wires[s] = wires[s], wires[s-1]
        crossings.append(frozenset((wires[s-1], wires[s])))
    return crossings

def default_crossing_selector(word, index):
    """
    Finds the first other crossing in the wiring diagram where the crossed wires are the
    same ones as the provided index

    :param word: word to search
    :param index: 1-indexed position of the reference crossing
    :returns: 1-indexed position of the first other crossing of the same pair of wires
    """
    if not 1 <= index <= len(word):
        raise IndexError(f'Index must be in 1..{len(word)}, got {index}')
    crossings = compute_crossings(word)
    reference = crossings[index-1]
    for i, crossing in enumerate(crossings):
        if i != index - 1 and crossing == reference:
            return i + 1
    raise ValueError(f'No {set(reference)} crossings in {word} except at position {index}')

class WiringDiagram:
    """
    Implementation of wiring diagrams and Little bumping

    :ivar __n_wires: number of wires in the diagram
    :ivar __word: word this wiring diagram is associated with
    """

    def __init__(self, word, n_wires=None):
        word = list(word)
        if any(s < 1 for s in word):
            raise ValueError(f'Letters of {word} must be positive integers')
        needed = max(word, default=0) + 1
        if n_wires is None:
            n_wires = needed
        elif n_wires < needed:
            raise ValueError(f'{word} needs at least {needed} wires')
        self.__word = word
        self.__n_wires = n_wires

    def __str__(self):
        return f'Word {self.__word} on {self.__n_wires} wires'

    def __repr__(self):
        return f'WiringDiagram({self.__word}, n_wires={self.__n_wires})'

    def _latex_(self):
        """
        Used by Sage's latex() and view(); requires \\usepackage{tikz}
        """
        return self.tikz_code()

    def copy(self):
        return WiringDiagram(self.__word, self.__n_wires)

    def get_word(self):
        return list(self.__word)

    def get_n_wires(self):
        return self.__n_wires

    def _check_position(self, position):
        if not 1 <= position <= len(self.__word):
            raise IndexError(f'Position must be in 1..{len(self.__word)}, got {position}')

    def tikz_code(self, wire_labels=None, wire_args=None, label_args=None):
        """
        Generates LaTeX to make a tikzpicture representation of this wiring diagram

        :param wire_labels: labels for the wires
        :param wire_args: arguments (color, thickness, etc.) to pass to tikz for wires
        :param label_args: arguments to pass to tikz for the wire labels

        :returns: LaTeX code as a string
        """

        word = self.get_word()
        n = self.get_n_wires()
        paths, final = compute_wire_paths(word, n)
        children = []

        # Label starting points
        for k in range(n):
            content = wire_labels[k] if wire_labels is not None else k + 1
            args = label_args[k] if label_args is not None else []
            children.append(TikZNode((0, k), content=content, args=args))

        # Construct TikZ paths for wires
        for k, path in enumerate(paths):
            nodes = [(j + 1, height) for j, height in enumerate(path)]
            wargs = wire_args[k] if wire_args is not None else []
            children.append(TikZDraw(nodes, args=wargs))

        # Label ending points
        for k in range(n):
            which_wire = final[k]
            content = wire_labels[which_wire-1] if wire_labels is not None else which_wire
            args = label_args[which_wire-1] if label_args is not None else []
            children.append(TikZNode((len(word) + 2, k), content=content, args=args))

        ctxt = CodeContext(0, '\t')
        picture = TikZPicture(children)
        return picture.generate_code(ctxt).code_string()

    def push(self, positions):
        """
        Pushes crossings at specified positions

        :param positions: list/tuple or integer corresponding to 1-indexed ind(ex|ices) to push at
        """
        if isinstance(positions, (list, tuple)):
            for position in positions:
                self.push_once(position)
        else:
            self.push_once(positions)

    def push_once(self, position):
        """
        Implementation of pushing a single index

        :param position: 1-indexed index to push at
        """
        self._check_position(position)
        word = self.get_word()
        word[position - 1] -= 1
        if min(word) == 0:
            word = [s + 1 for s in word]
            self.__n_wires += 1
        self.__word = word

    def bumpable_indices(self):
        """
        Determines which indices are bumpable

        :returns: list of integers in 1-indexed format
        """
        word = self.get_word()
        bumpable = []
        for i in range(len(word)):
            # check if a^{(i)} is reduced
            if is_reduced(word[:i] + word[i + 1:]):
                bumpable.append(i + 1)
        return bumpable

    def draw(self, ax=None, wire_labels=None):
        """
        Plot wiring diagram with matplotlib. Does not call plt.show().

        :param ax: matplotlib axis to draw on; a new figure is created if None
        :param wire_labels: labels for the wires
        :returns: the axis drawn on
        """
        if ax is None:
            _, ax = plt.subplots()

        word = self.get_word()
        n = self.get_n_wires()
        paths, final = compute_wire_paths(word, n)
        OFFSET = 0.5
        VERT_OFFSET = -0.05
        TEXT_OFFSET = 0.4

        # Label starting points
        for k in range(n):
            content = wire_labels[k] if wire_labels is not None else k + 1
            ax.text(0, k + VERT_OFFSET, str(content))

        # Plot wires
        x = [j + OFFSET for j in range(len(word) + 1)]
        for path in paths:
            ax.plot(x, path)

        # Label ending points
        for k in range(n):
            which_wire = final[k]
            content = wire_labels[which_wire-1] if wire_labels is not None else which_wire
            ax.text(len(word) + TEXT_OFFSET + OFFSET, k + VERT_OFFSET, str(content))

        ax.axis('off')
        ax.set_aspect(1)
        return ax

    def bump(self, position, crossing_selector=default_crossing_selector, track_bumps=False):
        """
        Implementation of Little bumps

        :param position: index (in 1-indexed format) to bump at
        :param crossing_selector: function used to determine which crossings to select if pushes aren't reduced
        :param track_bumps: if True, inform which indices are pushed and plot the pushed diagram each iteration of the algorithm
        :returns: list of 1-indexed positions pushed, in order
        """

        word = self.get_word()
        self._check_position(position)
        if not is_reduced(word):
            raise ValueError(f'{word} is not reduced')
        if not is_reduced(word[:position-1] + word[position:]):
            raise ValueError(f'Index {position} is not bumpable for {word}')

        pushed = []
        while True:
            self.push(position)
            pushed.append(position)
            if track_bumps:
                print(self)
                print(f'Pushed at position {position}')
                self.draw()
                plt.show()
            if is_reduced(self.get_word()):
                return pushed
            position = crossing_selector(self.get_word(), position)
