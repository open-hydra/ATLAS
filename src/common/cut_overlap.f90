!> Cut overlap of two blocks: the block H that owns the overlap cuts the block G along the boundary of H.
!> The cells of G are classified (0 untouched, 1 cut, 2 retired: inside H), the faces of the cut cells keep their open
!> part, every boundary facelet of H on the cut (BC 105) is split into pieces, one per cell of G it crosses, a cut cell
!> with less than half of its volume open is merged with one face neighbour, and the ghost cells of both blocks and the
!> retired cells get donor weights. Everything is built from triangles clipped by the 24 tetrahedra of the cells
!> (intersection_mod): the covered part of a face of G is its 4 fan triangles clipped by the cells of H, a piece is a
!> fan triangle of H clipped by a cell of G, and the covered volume of a cell of G is the cone sum over the closed
!> surface they make. Geometry only: no file is read or written here.
module cut_overlap_mod
  use grid_mod, only: block_type, mesh_cfg
  use intersection_mod, only: tet_planes_t, cellTetPlanes, clipTriangleByTet, polygonMoments, polygonCone, &
    hexCentroid24, cross_product, norm
  implicit none
  private

  public :: cut_face_mask_t, cut_fill_t, cut_result_t, box_hash_t
  public :: cut_pair, cell_size, cell_nodes, build_cell_hash, locate_point, owner_measure, donor_weights
  public :: block_scales, pair_snap
  public :: DONOR_PLAIN, DONOR_OWNER, DONOR_CUT

  ! Donor rules of donor_weights
  integer, parameter :: DONOR_PLAIN = 0   ! the trilinear weights of the 8 cells, none dropped
  integer, parameter :: DONOR_OWNER = 1   ! owner: interior cells, or first-layer ghost cells across one face
  integer, parameter :: DONOR_CUT   = 2   ! cut block: interior cells that are not retired, a group at its holder

  ! Facelets of one face of a block, (m, n) numbered as ijk2mn of grid_mod
  type :: cut_face_mask_t
    logical, allocatable :: m(:,:)
  end type cut_face_mask_t

  ! Donors of one target: a ghost cell of a facelet (face, fm, fn, layer) or a retired cell (face = 0)
  type :: cut_fill_t
    integer :: tgt(3) = 0
    integer :: face = 0, fm = 0, fn = 0, layer = 0
    real(8) :: x(3) = 0.d0             ! target position (24-tetrahedron centroid of the target cell)
    integer :: n = 0                   ! donors written
    integer :: d(3,8) = 0              ! donor cells
    real(8) :: w(8) = 0.d0             ! their weights, > 0, sum 1
    integer :: nraw = 0                ! trilinear vertices of nonzero weight, before the rule
    integer :: draw(3,8) = 0
    real(8) :: wraw(8) = 0.d0
    integer :: ndrop = 0               ! vertices the rule dropped
  end type cut_fill_t

  ! Everything one pair gives: classes, groups, open faces, pieces, fills, and the diagnostics of the checks
  type :: cut_result_t
    integer :: iH = 0, iG = 0
    integer :: nG(3) = 0, nH(3) = 0
    real(8) :: snap = 0.d0
    real(8) :: ru = 1.d0                      ! factor of the round-off thresholds: snap / (1e-12 min(h_G, h_H)), >= 1
    integer, allocatable :: cls(:,:,:)        ! class of the interior cells of G: 0, 1 (cut) or 2 (retired)
    logical, allocatable :: shell(:,:,:)      ! cells of G whose box meets the boundary of H
    real(8), allocatable :: vraw(:,:,:)       ! open volume before the floor: V - covered volume
    real(8), allocatable :: vopen(:,:,:)      ! written open volume (class 1), V (class 0), 0 (class 2)
    real(8), allocatable :: xpos(:,:,:,:)     ! (3,i,j,k) open centroid (class 1), else the 24-tetrahedron centroid
    real(8), allocatable :: psum(:,:,:,:)     ! (3,i,j,k) sum of the piece vectors of the cell
    integer, allocatable :: grp(:,:,:)        ! group number (0: none)
    integer, allocatable :: hold(:,:,:,:)     ! (3,i,j,k) holder of the cell (the cell itself when not merged)
    integer :: ngroup = 0
    integer, allocatable :: gsmall(:,:), gpart(:,:)   ! (3, ngroup) the small cell and its partner
    ! faces of cut cells whose open part is not the whole face, and faces between active and retired cells
    integer :: nface = 0
    integer, allocatable :: fkey(:,:)         ! (4, nface) d, i, j, k: the face at index (.)(d) along d
    real(8), allocatable :: fs(:,:), fx(:,:)  ! (3, nface) open area vector along +d (0: closed), centroid
    ! pieces: (105 facelet of H, cell of G)
    integer :: npc = 0
    integer, allocatable :: ph(:,:)           ! (4, npc) cell of H behind the facelet, face number
    integer, allocatable :: pf(:,:)           ! (2, npc) facelet (m, n)
    integer, allocatable :: pg(:,:)           ! (3, npc) cell of G
    real(8), allocatable :: ps(:,:), px(:,:)  ! (3, npc) area vector out of H, centroid
    ! fills
    integer :: nret = 0, n105 = 0, n106 = 0
    type(cut_fill_t), allocatable :: ret(:), f105(:), f106(:)
    ! diagnostics
    real(8) :: closure = 0.d0                 ! max over class-1 cells of |sum open faces - sum pieces| / h^2
    real(8) :: omin = huge(1.d0), omax = -huge(1.d0)   ! raw open fraction over the shell cells
    real(8) :: vcut = 0.d0, vdiv = 0.d0       ! covered volume by cells and by the divergence theorem
    real(8) :: pdefect = 0.d0                 ! max over 105 facelets of |sum pieces - facelet area vector| / area
    integer :: ierr = 0
    character(len=600) :: msg = ''
  end type cut_result_t

  ! Uniform bucket grid over the boxes of items (cells or triangles)
  type :: box_hash_t
    integer :: n = 0
    integer :: lb(3) = 1, ub(3) = 1        ! cell range when the items are cells (id: i fastest, then j, k)
    real(8) :: lo(3) = 0.d0, dx(3) = 1.d0
    integer :: nb(3) = 1
    real(8), allocatable :: blo(:,:), bhi(:,:)
    integer, allocatable :: first(:), item(:), stamp(:)
    integer :: tick = 0
  end type box_hash_t

  real(8), parameter :: O_RETIRED = 1.d-13, O_UNCUT = 1.d-12, V_FLOOR = 1.d-13
  ! a cut cell is small (merged) when its open fraction is below 0.5 - 1e-12: a fraction of 0.5 in exact arithmetic
  ! (a face of the owner on a mid-plane of the cells) is not small whatever its round-off
  real(8), parameter :: O_SMALL = 0.5d0 - 1.d-12

contains

  ! ------------------------------------------------------------------------------------------------------------- cells

  ! The 8 nodes of cell (i, j, k) in the chimera order: node 1 + 4a + b + 2c is corner (a, b, c)
  function cell_nodes(b, i, j, k) result(v)
    class(block_type), intent(in) :: b
    integer, intent(in) :: i, j, k
    real(8) :: v(3,8)
    integer :: a, bb, c
    do c = 0, 1; do bb = 0, 1; do a = 0, 1
      v(:, 1 + 4*a + bb + 2*c) = b%node(i-1+a, j-1+bb, k-1+c)%c(1:3)
    enddo; enddo; enddo
  end function cell_nodes

  ! Size of a cell: V^(1/3) on a 3-D mesh, sqrt(V/t) on a 2-D or wedge mesh, t the mean length of its four k-edges
  real(8) function cell_size(b, i, j, k)
    class(block_type), intent(in) :: b
    integer, intent(in) :: i, j, k
    real(8) :: t
    integer :: a, bb
    if (mesh_cfg%meshType == 3) then
      cell_size = b%vol(i,j,k)**(1.d0/3.d0)
    else
      t = 0.d0
      do bb = 0, 1; do a = 0, 1
        t = t + norm(b%node(i-1+a, j-1+bb, k)%c(1:3) - b%node(i-1+a, j-1+bb, k-1)%c(1:3))
      enddo; enddo
      t = t/4.d0
      cell_size = sqrt(b%vol(i,j,k)/t)
    endif
  end function cell_size

  ! Scales of a block: the smallest size of its interior cells, the largest |coordinate| of its nodes (ghost nodes
  ! included)
  subroutine block_scales(b, hmin, xmax)
    class(block_type), intent(in) :: b
    real(8), intent(out) :: hmin, xmax
    integer :: i, j, k
    hmin = huge(1.d0)
    do k = 1, b%dim(3); do j = 1, b%dim(2); do i = 1, b%dim(1)
      hmin = min(hmin, cell_size(b, i, j, k))
    enddo; enddo; enddo
    xmax = 0.d0
    do k = lbound(b%node, 3), ubound(b%node, 3)
      do j = lbound(b%node, 2), ubound(b%node, 2)
        do i = lbound(b%node, 1), ubound(b%node, 1)
          xmax = max(xmax, maxval(abs(b%node(i,j,k)%c(1:3))))
        enddo
      enddo
    enddo
  end subroutine block_scales

  ! Distance under which a point is taken on a plane, for two blocks of scales (hA, xA) and (hB, xB) (block_scales):
  ! 1e-12 of the smaller cell size, or 64 round-off units of the larger coordinate when that is larger. A point on a
  ! plane is off it by the round-off of its coordinates, about eps |X|: above 1e-12 h on cells smaller than 1.4e-2
  ! of their coordinates
  pure real(8) function pair_snap(hA, hB, xA, xB)
    real(8), intent(in) :: hA, hB, xA, xB
    pair_snap = max(1.d-12*min(hA, hB), 64.d0*epsilon(1.d0)*max(xA, xB))
  end function pair_snap

  ! Sign of the frame (i, j, k) of a block: +1 right-handed, -1 left-handed: the sign of the sum of the signed
  ! 24-tetrahedron volumes of its interior cells (one flat or inverted cell does not turn it). Not the edges of the
  ! corner cell read as node(0,0,0): with that constant subscript ifx 2023.1 at -O2 drops the lower-bound offset of the
  ! first dimension and reads the ghost node (-2, 0, 0)
  real(8) function handedness(b)
    class(block_type), intent(in) :: b
    real(8) :: s, sv, vol, x(3)
    integer :: i, j, k
    s = 0.d0
    do k = 1, b%dim(3); do j = 1, b%dim(2); do i = 1, b%dim(1)
      call hexCentroid24(cell_nodes(b, i, j, k), vol, x, sv)
      s = s + sv
    enddo; enddo; enddo
    handedness = sign(1.d0, s)
  end function handedness

  ! Nodes of the face at node index nf along d of the cell column (i, j, k) (the two other indices are cells), as a
  ! cycle whose area vector points along increasing index d (sg = handedness of the block)
  function face_quad(b, d, idx, sg) result(q)
    class(block_type), intent(in) :: b
    integer, intent(in) :: d, idx(3)
    real(8), intent(in) :: sg
    real(8) :: q(3,4), t(3)
    integer :: i, j, k
    i = idx(1); j = idx(2); k = idx(3)
    select case (d)
    case (1)
      q(:,1) = b%node(i, j-1, k-1)%c(1:3); q(:,2) = b%node(i, j, k-1)%c(1:3)
      q(:,3) = b%node(i, j, k)%c(1:3);     q(:,4) = b%node(i, j-1, k)%c(1:3)
    case (2)
      q(:,1) = b%node(i-1, j, k-1)%c(1:3); q(:,2) = b%node(i-1, j, k)%c(1:3)
      q(:,3) = b%node(i, j, k)%c(1:3);     q(:,4) = b%node(i, j, k-1)%c(1:3)
    case default
      q(:,1) = b%node(i-1, j-1, k)%c(1:3); q(:,2) = b%node(i, j-1, k)%c(1:3)
      q(:,3) = b%node(i, j, k)%c(1:3);     q(:,4) = b%node(i-1, j, k)%c(1:3)
    end select
    if (sg < 0.d0) then
      t = q(:,2); q(:,2) = q(:,4); q(:,4) = t
    endif
  end function face_quad

  ! The four triangles of the quad q about its node mean, in the sense of q
  subroutine fan(q, t)
    real(8), intent(in)  :: q(3,4)
    real(8), intent(out) :: t(3,3,4)
    real(8) :: m(3)
    integer :: e
    m = (q(:,1) + q(:,2) + q(:,3) + q(:,4))/4.d0
    do e = 1, 4
      t(:,1,e) = m
      t(:,2,e) = q(:,e)
      t(:,3,e) = q(:,mod(e,4) + 1)
    enddo
  end subroutine fan

  ! Facelet (m, n) of face f of a block of n cells: the interior cell behind it, the node index of the face along d,
  ! and the ghost cell of layer l beyond it
  subroutine facelet_cells(f, m, n, nn, l, inner, nf, ghost)
    integer, intent(in)  :: f, m, n, nn(3), l
    integer, intent(out) :: inner(3), nf, ghost(3)
    integer :: d
    d = (f + 1)/2
    select case (d)
    case (1); inner = [1, m, n]
    case (2); inner = [m, 1, n]
    case default; inner = [m, n, 1]
    end select
    if (mod(f, 2) == 0) inner(d) = nn(d)
    ghost = inner
    if (mod(f, 2) == 1) then
      nf = 0
      ghost(d) = 1 - l
    else
      nf = nn(d)
      ghost(d) = nn(d) + l
    endif
  end subroutine facelet_cells

  ! --------------------------------------------------------------------------------------------------------- hashes

  ! Bucket grid over the boxes blo(:,i)..bhi(:,i) of n items
  subroutine build_hash(h, blo, bhi)
    type(box_hash_t), intent(inout) :: h
    real(8), intent(in) :: blo(:,:), bhi(:,:)
    real(8) :: ext(3), mext(3)
    integer :: n, i, d, b0(3), b1(3), a, bb, c, nbt, p
    integer, allocatable :: cnt(:)
    n = size(blo, 2)
    h%n = n
    allocate(h%blo(3,n), h%bhi(3,n), h%stamp(n))
    h%blo = blo
    h%bhi = bhi
    h%stamp = 0
    h%tick = 0
    if (n == 0) then
      h%nb = 1
      allocate(h%first(2), h%item(0))
      h%first = 1
      return
    endif
    h%lo = minval(blo, dim=2)
    ext = maxval(bhi, dim=2) - h%lo
    do d = 1, 3
      mext(d) = sum(bhi(d,:) - blo(d,:))/n
      if (mext(d) > 0.d0 .and. ext(d) > 0.d0) then
        h%nb(d) = max(1, min(int(ext(d)/mext(d)), 256))
      else
        h%nb(d) = 1
      endif
      if (ext(d) > 0.d0) then
        h%dx(d) = ext(d)/h%nb(d)
      else
        h%dx(d) = 1.d0
      endif
    enddo
    nbt = product(h%nb)
    allocate(cnt(nbt + 1))
    cnt = 0
    do p = 1, 2
      if (p == 2) then
        allocate(h%first(nbt + 1))
        h%first(1) = 1
        do i = 1, nbt
          h%first(i+1) = h%first(i) + cnt(i)
        enddo
        allocate(h%item(h%first(nbt+1) - 1))
        cnt = 0
      endif
      do i = 1, n
        call bucket_range(h, blo(:,i), bhi(:,i), b0, b1)
        do c = b0(3), b1(3); do bb = b0(2), b1(2); do a = b0(1), b1(1)
          d = 1 + a + h%nb(1)*(bb + h%nb(2)*c)
          if (p == 2) h%item(h%first(d) + cnt(d)) = i
          cnt(d) = cnt(d) + 1
        enddo; enddo; enddo
      enddo
    enddo
  end subroutine build_hash

  pure subroutine bucket_range(h, lo, hi, b0, b1)
    type(box_hash_t), intent(in) :: h
    real(8), intent(in) :: lo(3), hi(3)
    integer, intent(out) :: b0(3), b1(3)
    integer :: d
    do d = 1, 3
      b0(d) = min(max(int((lo(d) - h%lo(d))/h%dx(d)), 0), h%nb(d) - 1)
      b1(d) = min(max(int((hi(d) - h%lo(d))/h%dx(d)), 0), h%nb(d) - 1)
    enddo
  end subroutine bucket_range

  ! Items whose box meets qlo..qhi, in increasing id. The query marks the items it visits in h (tick, stamp): a hash
  ! serves one query at a time, and a loop that queries one hash from several threads needs a copy per thread
  subroutine hash_query(h, qlo, qhi, ids, nid)
    type(box_hash_t), intent(inout) :: h
    real(8), intent(in) :: qlo(3), qhi(3)
    integer, allocatable, intent(inout) :: ids(:)
    integer, intent(out) :: nid
    integer :: b0(3), b1(3), a, bb, c, d, p, it
    integer, allocatable :: tmp(:)
    nid = 0
    if (.not. allocated(ids)) allocate(ids(64))
    if (h%n == 0) return
    if (any(qhi < h%lo) .or. any(qlo > h%lo + h%dx*h%nb)) return
    h%tick = h%tick + 1
    call bucket_range(h, qlo, qhi, b0, b1)
    do c = b0(3), b1(3); do bb = b0(2), b1(2); do a = b0(1), b1(1)
      d = 1 + a + h%nb(1)*(bb + h%nb(2)*c)
      do p = h%first(d), h%first(d+1) - 1
        it = h%item(p)
        if (h%stamp(it) == h%tick) cycle
        h%stamp(it) = h%tick
        if (any(h%blo(:,it) > qhi) .or. any(qlo > h%bhi(:,it))) cycle
        nid = nid + 1
        if (nid > size(ids)) then
          allocate(tmp(2*size(ids)))
          tmp(1:nid-1) = ids(1:nid-1)
          call move_alloc(tmp, ids)
        endif
        ids(nid) = it
      enddo
    enddo; enddo; enddo
    call sort_int(ids, nid)
  end subroutine hash_query

  pure subroutine sort_int(a, n)
    integer, intent(inout) :: a(:)
    integer, intent(in) :: n
    integer :: i, j, t
    do i = 2, n
      t = a(i)
      j = i - 1
      do while (j >= 1)
        if (a(j) <= t) exit
        a(j+1) = a(j)
        j = j - 1
      enddo
      a(j+1) = t
    enddo
  end subroutine sort_int

  ! Bucket grid over the boxes of the cells lb..ub of a block (ghost cells included when the range does)
  subroutine build_cell_hash(b, lb, ub, h)
    class(block_type), intent(in) :: b
    integer, intent(in) :: lb(3), ub(3)
    type(box_hash_t), intent(out) :: h
    real(8), allocatable :: blo(:,:), bhi(:,:)
    real(8) :: v(3,8)
    integer :: i, j, k, id, n
    n = product(ub - lb + 1)
    allocate(blo(3,n), bhi(3,n))
    do k = lb(3), ub(3); do j = lb(2), ub(2); do i = lb(1), ub(1)
      id = cell_id(lb, ub, i, j, k)
      v = cell_nodes(b, i, j, k)
      blo(:,id) = minval(v, dim=2)
      bhi(:,id) = maxval(v, dim=2)
    enddo; enddo; enddo
    call build_hash(h, blo, bhi)
    h%lb = lb
    h%ub = ub
  end subroutine build_cell_hash

  pure integer function cell_id(lb, ub, i, j, k)
    integer, intent(in) :: lb(3), ub(3), i, j, k
    cell_id = 1 + (i - lb(1)) + (ub(1) - lb(1) + 1)*((j - lb(2)) + (ub(2) - lb(2) + 1)*(k - lb(3)))
  end function cell_id

  pure function id_cell(lb, ub, id) result(ijk)
    integer, intent(in) :: lb(3), ub(3), id
    integer :: ijk(3), r, n1, n2
    n1 = ub(1) - lb(1) + 1
    n2 = ub(2) - lb(2) + 1
    r = id - 1
    ijk(1) = lb(1) + mod(r, n1)
    ijk(2) = lb(2) + mod(r/n1, n2)
    ijk(3) = lb(3) + r/(n1*n2)
  end function id_cell

  ! The cell of h's range holding P: P in one of its 24 tetrahedra with every distance >= -snap; the first such cell
  ! in (k, j, i) order
  subroutine locate_point(b, h, P, snap, ijk, found)
    class(block_type), intent(in) :: b
    type(box_hash_t), intent(inout) :: h
    real(8), intent(in) :: P(3), snap
    integer, intent(out) :: ijk(3)
    logical, intent(out) :: found
    type(tet_planes_t) :: tp(24)
    integer, allocatable :: ids(:)
    real(8) :: v(3,8), pl(3)
    integer :: nid, c, n, ip
    logical :: inside
    found = .false.
    ijk = 0
    call hash_query(h, P - snap, P + snap, ids, nid)
    do c = 1, nid
      ijk = id_cell(h%lb, h%ub, ids(c))
      v = cell_nodes(b, ijk(1), ijk(2), ijk(3))
      call cellTetPlanes(v, v(:,1), tp)
      pl = P - v(:,1)
      do n = 1, 24
        if (tp(n)%s == 0.d0) cycle
        inside = .true.
        do ip = 1, 4
          if (dot_product(tp(n)%m(:,ip), pl - tp(n)%q(:,ip)) < -snap) then
            inside = .false.
            exit
          endif
        enddo
        if (inside) then
          found = .true.
          return
        endif
      enddo
    enddo
    ijk = 0
  end subroutine locate_point

  ! Mean cell size over the interior cells of A whose node mean lies inside B, and over those of B inside A; a block
  ! with no such cell is not measured there (huge): the other block owns, the lower one when neither is measured
  subroutine owner_measure(blk, iA, iB, snap, hA, hB)
    class(block_type), intent(in) :: blk(:)
    integer, intent(in) :: iA, iB
    real(8), intent(in) :: snap
    real(8), intent(out) :: hA, hB
    call mean_inside(blk(iA), blk(iB), hA)
    call mean_inside(blk(iB), blk(iA), hB)
  contains
    subroutine mean_inside(a, o, hm)
      class(block_type), intent(in) :: a, o
      real(8), intent(out) :: hm
      type(box_hash_t) :: ho
      integer :: i, j, k, ijk(3), cnt
      logical :: found
      call build_cell_hash(o, [1,1,1], o%dim, ho)
      hm = 0.d0
      cnt = 0
      do k = 1, a%dim(3); do j = 1, a%dim(2); do i = 1, a%dim(1)
        call locate_point(o, ho, sum(cell_nodes(a, i, j, k), dim=2)/8.d0, snap, ijk, found)
        if (.not. found) cycle
        hm = hm + cell_size(a, i, j, k)
        cnt = cnt + 1
      enddo; enddo; enddo
      if (cnt > 0) then
        hm = hm/cnt
      else
        hm = huge(1.d0)
      endif
    end subroutine mean_inside
  end subroutine owner_measure

  ! ------------------------------------------------------------------------------------------------- donor weights

  ! Trilinear weights of the point P in the lattice of the 24-tetrahedron centroids of the cells of b: the 8 cells
  ! base..base+1 whose trilinear map holds P (Newton from s = 1/2, the base shifted while s leaves [0, 1]), parametric
  ! coordinates within 1e-12 of 0 or 1 set to 0 or 1, zero weights left out; then the rule. start = a cell next to P.
  ! cls and hold (class and holder of the interior cells) are read by DONOR_CUT only. ru (default 1) multiplies the
  ! round-off thresholds (the Newton stops, the parametric range). ierr: 1 no convergence or singular map, 2 the
  ! lattice leaves the cells of b, 3 no donor left after the rule.
  subroutine donor_weights(b, P, rule, start, n, ijk, w, ndrop, ierr, nraw, rijk, rw, cls, hold, ru)
    class(block_type), intent(in) :: b
    real(8), intent(in) :: P(3)
    integer, intent(in) :: rule, start(3)
    integer, intent(out) :: n, ijk(3,8), ndrop, ierr
    real(8), intent(out) :: w(8)
    integer, intent(out), optional :: nraw, rijk(3,8)
    real(8), intent(out), optional :: rw(8)
    integer, intent(in), optional :: cls(:,:,:), hold(:,:,:,:)
    real(8), intent(in), optional :: ru
    real(8) :: xv(3,8), s(3), x(3), jac(3,3), ds(3), det, vol, sh(3), wt, wsum, sw(8), dn, dprev, r
    integer :: base(3), lo(3), hi(3), it, nshift, a, bb, c, m, v(3), nd, kept, d, q
    integer :: cijk(3,8)
    logical :: conv, two_d
    n = 0; ijk = 0; w = 0.d0; ndrop = 0; ierr = 0
    r = 1.d0
    if (present(ru)) r = ru
    if (present(nraw)) nraw = 0
    if (present(rijk)) rijk = 0
    if (present(rw)) rw = 0.d0
    lo = lbound(b%vol)
    hi = ubound(b%vol)
    two_d = lo(3) == hi(3)
    base = start
    if (two_d) base(3) = lo(3)
    do nshift = 0, 5
      if (any(base < lo) .or. any(base + merge([1,1,0], [1,1,1], two_d) > hi)) then
        ierr = 2
        return
      endif
      do c = 0, 1; do bb = 0, 1; do a = 0, 1
        m = 1 + a + 2*bb + 4*c
        cijk(:,m) = base + [a, bb, c]
        if (two_d) cijk(3,m) = base(3)
        call hexCentroid24(cell_nodes(b, cijk(1,m), cijk(2,m), cijk(3,m)), vol, xv(:,m))
      enddo; enddo; enddo
      s = 0.5d0
      if (two_d) s(3) = 0.d0
      conv = .false.
      dprev = huge(1.d0)
      do it = 1, 20
        call trimap(xv, s, x, jac)
        if (two_d) then
          jac(:,3) = [0.d0, 0.d0, 1.d0]
          x(3) = P(3)
        endif
        det = dot_product(jac(:,1), cross_product(jac(:,2), jac(:,3)))
        if (.not. (abs(det) > 1.d-300) .or. abs(det) > huge(1.d0)) then
          ierr = 1
          return
        endif
        ds = solve3(jac, P - x, det)
        if (two_d) ds(3) = 0.d0
        s = s + ds
        ! converged: a step below 1e-14, or a small step that no longer halves (the round-off of the map)
        dn = sum(abs(ds))
        if (dn < r*1.d-14 .or. (dn < r*1.d-10 .and. dn >= 0.5d0*dprev)) then
          conv = .true.
          exit
        endif
        dprev = dn
      enddo
      if (.not. conv) then
        ierr = 1
        return
      endif
      if (all(s >= -r*1.d-12 .and. s <= 1.d0 + r*1.d-12)) exit
      if (nshift == 5) then
        ierr = 1
        return
      endif
      do d = 1, 3
        if (s(d) < -r*1.d-12) base(d) = base(d) - 1
        if (s(d) > 1.d0 + r*1.d-12) base(d) = base(d) + 1
      enddo
    enddo
    do d = 1, 3
      if (abs(s(d)) <= r*1.d-12) s(d) = 0.d0
      if (abs(s(d) - 1.d0) <= r*1.d-12) s(d) = 1.d0
    enddo
    ! raw weights, in the vertex order a fastest
    nd = 0
    do m = 1, 8
      a = mod(m - 1, 2); bb = mod((m - 1)/2, 2); c = (m - 1)/4
      if (two_d .and. c == 1) cycle
      sh = [merge(s(1), 1.d0 - s(1), a == 1), merge(s(2), 1.d0 - s(2), bb == 1), &
            merge(s(3), 1.d0 - s(3), c == 1)]
      if (two_d) sh(3) = 1.d0
      wt = sh(1)*sh(2)*sh(3)
      if (wt == 0.d0) cycle
      nd = nd + 1
      sw(nd) = wt
      cijk(:,nd) = cijk(:,m)
    enddo
    if (present(nraw)) nraw = nd
    if (present(rijk)) rijk(:,1:nd) = cijk(:,1:nd)
    if (present(rw)) rw(1:nd) = sw(1:nd)
    ! the rule
    kept = 0
    wsum = 0.d0
    do m = 1, nd
      v = cijk(:,m)
      select case (rule)
      case (DONOR_OWNER)
        q = count(v < 1 .or. v > b%dim)
        if (q > 1) then
          ndrop = ndrop + 1
          cycle
        endif
        if (q == 1) then
          if (.not. any(v == 0 .or. v == b%dim + 1)) then
            ndrop = ndrop + 1
            cycle
          endif
        endif
      case (DONOR_CUT)
        if (any(v < 1 .or. v > b%dim)) then
          ndrop = ndrop + 1
          cycle
        endif
        if (cls(v(1), v(2), v(3)) == 2) then
          ndrop = ndrop + 1
          cycle
        endif
        v = hold(:, v(1), v(2), v(3))
      end select
      ! a group already written takes the weight of its other member
      do q = 1, kept
        if (all(ijk(:,q) == v)) exit
      enddo
      if (q > kept) then
        kept = kept + 1
        ijk(:,kept) = v
        w(kept) = 0.d0
      endif
      w(q) = w(q) + sw(m)
      wsum = wsum + sw(m)
    enddo
    if (kept == 0 .or. .not. (wsum > 0.d0)) then
      ierr = 3
      return
    endif
    n = kept
    w(1:n) = w(1:n)/wsum
  end subroutine donor_weights

  ! Trilinear map of the 8 points xv (vertex m = 1 + a + 2b + 4c) at s, and its Jacobian
  pure subroutine trimap(xv, s, x, jac)
    real(8), intent(in) :: xv(3,8), s(3)
    real(8), intent(out) :: x(3), jac(3,3)
    real(8) :: l(0:1,3), dl(0:1)
    integer :: a, b, c, m, d
    do d = 1, 3
      l(0,d) = 1.d0 - s(d)
      l(1,d) = s(d)
    enddo
    dl(0) = -1.d0
    dl(1) = 1.d0
    x = 0.d0
    jac = 0.d0
    do c = 0, 1; do b = 0, 1; do a = 0, 1
      m = 1 + a + 2*b + 4*c
      x = x + l(a,1)*l(b,2)*l(c,3)*xv(:,m)
      jac(:,1) = jac(:,1) + dl(a)*l(b,2)*l(c,3)*xv(:,m)
      jac(:,2) = jac(:,2) + l(a,1)*dl(b)*l(c,3)*xv(:,m)
      jac(:,3) = jac(:,3) + l(a,1)*l(b,2)*dl(c)*xv(:,m)
    enddo; enddo; enddo
  end subroutine trimap

  ! Solution of jac y = r by Cramer's rule (det = det jac /= 0)
  function solve3(jac, r, det) result(y)
    real(8), intent(in) :: jac(3,3), r(3), det
    real(8) :: y(3)
    y(1) = dot_product(r, cross_product(jac(:,2), jac(:,3)))/det
    y(2) = dot_product(jac(:,1), cross_product(r, jac(:,3)))/det
    y(3) = dot_product(jac(:,1), cross_product(jac(:,2), r))/det
  end function solve3

  ! --------------------------------------------------------------------------------------------------------- the pair

  ! Block G = blk(iG) cut by block H = blk(iH), which owns the overlap. is105(f)%m: the facelets of face f of H on the
  ! cut (BC 105); is106(f)%m: the facelets of face f of G inside H (BC 106); an unallocated mask is a face without
  ! any. snap: the distance under which a point is taken on a plane (pair_snap); every round-off threshold of the
  ! checks is multiplied by ru = snap / (1e-12 min(h_G, h_H)), at least 1 (res%ru), the closure stop up to 5e-10 h^2
  ! (below the readers' 1e-9 h^2); not the small-cell band, nor the floor of the open volume. ru above 1e6 stops the
  ! pair: its cells are too small for their coordinates in double precision. res%ierr /= 0 on a failed check, with
  ! res%msg; the lists of res are then incomplete.
  subroutine cut_pair(blk, iH, iG, is105, is106, snap, res)
    class(block_type), intent(in) :: blk(:)
    integer, intent(in) :: iH, iG
    type(cut_face_mask_t), intent(in) :: is105(6), is106(6)
    real(8), intent(in) :: snap
    type(cut_result_t), intent(out) :: res

    integer :: nG(3), nH(3), lbG(3), ubG(3), lbH(3), ubH(3)
    real(8) :: sgG, sgH, xo(3)
    real(8), allocatable :: x24G(:,:,:,:), x24H(:,:,:,:), xnG(:,:,:,:)
    real(8) :: cdiv, ccut                 ! rounding errors carried by the compensated sums res%vdiv, res%vcut
    real(8) :: ru, hminG, hminH, xmaxG, xmaxH
    character(len=300) :: tmsg
    real(8), allocatable :: vcov(:,:,:), mcov(:,:,:,:)
    logical, allocatable :: hasp(:,:,:)
    type(box_hash_t) :: hTri, hHi, hHa, hGi, hGa
    ! lazily built tetrahedra of cells of H (with the inclusive boundary planes) and of cells of G
    integer, allocatable :: slotH(:,:,:), slotG(:,:,:)
    type(tet_planes_t), allocatable :: tetH(:,:), tetG(:,:)
    real(8), allocatable :: oH(:,:), oG(:,:)
    integer :: nslotH, nslotG
    ! shell faces of G
    integer, allocatable :: fid1(:,:,:), fid2(:,:,:), fid3(:,:,:)
    integer :: nsf
    integer, allocatable :: sfkey(:,:)
    real(8), allocatable :: sfS(:,:), sfA(:), sfX(:,:), scS(:,:), scA(:), scX(:,:), sfm(:,:)
    integer :: i, j, k, d

    res%iH = iH
    res%iG = iG
    res%snap = snap
    cdiv = 0.d0
    ccut = 0.d0
    nG = blk(iG)%dim
    nH = blk(iH)%dim
    res%nG = nG
    res%nH = nH
    lbG = lbound(blk(iG)%vol); ubG = ubound(blk(iG)%vol)
    lbH = lbound(blk(iH)%vol); ubH = ubound(blk(iH)%vol)
    sgG = handedness(blk(iG))
    sgH = handedness(blk(iH))

    allocate(res%cls(nG(1),nG(2),nG(3)), res%shell(nG(1),nG(2),nG(3)), res%vraw(nG(1),nG(2),nG(3)), &
      res%vopen(nG(1),nG(2),nG(3)), res%xpos(3,nG(1),nG(2),nG(3)), res%psum(3,nG(1),nG(2),nG(3)), &
      res%grp(nG(1),nG(2),nG(3)), res%hold(3,nG(1),nG(2),nG(3)))
    allocate(vcov(nG(1),nG(2),nG(3)), mcov(3,nG(1),nG(2),nG(3)), hasp(nG(1),nG(2),nG(3)))
    res%cls = -1
    res%shell = .false.
    res%vraw = 0.d0
    res%vopen = 0.d0
    res%xpos = 0.d0
    res%psum = 0.d0
    res%grp = 0
    vcov = 0.d0
    mcov = 0.d0
    hasp = .false.
    call refuse_flat(iG, sgG)
    call refuse_flat(iH, sgH)
    if (res%ierr /= 0) return
    call block_scales(blk(iG), hminG, xmaxG)
    call block_scales(blk(iH), hminH, xmaxH)
    ru = max(1.d0, snap/(1.d-12*min(hminG, hminH)))
    res%ru = ru
    if (ru > 1.d6) then
      write(tmsg,'(A,I0,A,I0,A,ES9.2,A,ES9.2,A,ES9.2,A)') '[ERROR] chimera-cut: blocks ', iH, ' and ', iG, &
        ': the smallest cell (', min(hminG, hminH), ' m) is ', max(xmaxG, xmaxH)/min(hminG, hminH), &
        ' times smaller than the largest coordinate (', max(xmaxG, xmaxH), &
        ' m): the cells are too small for their coordinates in double precision'
      call fail(12, trim(tmsg))
      return
    endif

    ! 24-tetrahedron centroids of every cell of both blocks, ghost cells included; node means of G's cells
    allocate(x24G(3, lbG(1):ubG(1), lbG(2):ubG(2), lbG(3):ubG(3)), x24H(3, lbH(1):ubH(1), lbH(2):ubH(2), lbH(3):ubH(3)))
    allocate(xnG(3, nG(1), nG(2), nG(3)))
    call centroids(blk(iG), lbG, ubG, x24G)
    call centroids(blk(iH), lbH, ubH, x24H)
    do k = 1, nG(3); do j = 1, nG(2); do i = 1, nG(1)
      xnG(:,i,j,k) = sum(cell_nodes(blk(iG), i, j, k), dim=2)/8.d0
      res%xpos(:,i,j,k) = x24G(:,i,j,k)
      res%hold(:,i,j,k) = [i, j, k]
    enddo; enddo; enddo
    ! reference point of the divergence-theorem volume: the centre of H's bounding box
    xo = 0.5d0*(blk(iH)%block_bounding_min + blk(iH)%block_bounding_max)

    call build_cell_hash(blk(iH), [1,1,1], nH, hHi)
    call build_cell_hash(blk(iH), lbH, ubH, hHa)
    call build_cell_hash(blk(iG), [1,1,1], nG, hGi)
    call build_cell_hash(blk(iG), lbG, ubG, hGa)
    allocate(slotH(nH(1),nH(2),nH(3)), slotG(nG(1),nG(2),nG(3)))
    slotH = 0
    slotG = 0
    nslotH = 0
    nslotG = 0
    allocate(tetH(24,16), tetG(24,16), oH(3,16), oG(3,16))

    call find_shell()
    call classify_components()
    if (res%ierr /= 0) return
    call clip_faces()
    if (res%ierr /= 0) return
    call clip_pieces()
    if (res%ierr /= 0) return
    call shell_classes()
    if (res%ierr /= 0) return
    call open_faces()
    if (res%ierr /= 0) return
    call check_volume()
    if (res%ierr /= 0) return
    call merge_small()
    if (res%ierr /= 0) return
    call coverage_106()
    if (res%ierr /= 0) return
    call fills()

  contains

    subroutine fail(code, text)
      integer, intent(in) :: code
      character(len=*), intent(in) :: text
      if (res%ierr /= 0) return
      res%ierr = code
      res%msg = text
    end subroutine fail

    ! A cell of block ib whose signed 24-tetrahedron volume, taken in the frame of the block (sg), is not above
    ! 1e-12 of the cube of its node-box diagonal is flat or inverted: it has no volume to cut or to divide by
    subroutine refuse_flat(ib, sg)
      integer, intent(in) :: ib
      real(8), intent(in) :: sg
      real(8) :: v(3,8), vol, sv, x(3), dg
      integer :: i, j, k
      character(len=300) :: t
      if (res%ierr /= 0) return
      do k = 1, blk(ib)%dim(3); do j = 1, blk(ib)%dim(2); do i = 1, blk(ib)%dim(1)
        v = cell_nodes(blk(ib), i, j, k)
        call hexCentroid24(v, vol, x, sv)
        dg = norm(maxval(v, dim=2) - minval(v, dim=2))
        if (sg*sv > 1.d-12*dg**3) cycle
        write(t,'(A,I0,A,3(I0,A),ES9.2,A,ES9.2,A)') '[ERROR] chimera-cut: block ', ib, ' cell (', i, ', ', j, ', ', &
          k, '): signed volume ', sg*sv, ' m3, not above 1e-12 of its node-box diagonal cubed (', dg**3, &
          ' m3): a flat or inverted cell cannot be cut'
        call fail(11, trim(t))
        return
      enddo; enddo; enddo
    end subroutine refuse_flat

    subroutine centroids(b, lb, ub, x)
      class(block_type), intent(in) :: b
      integer, intent(in) :: lb(3), ub(3)
      real(8), intent(out) :: x(:,lb(1):,lb(2):,lb(3):)
      real(8) :: vol
      integer :: i, j, k
      do k = lb(3), ub(3); do j = lb(2), ub(2); do i = lb(1), ub(1)
        call hexCentroid24(cell_nodes(b, i, j, k), vol, x(:,i,j,k))
      enddo; enddo; enddo
    end subroutine centroids

    ! Tetrahedra of cell (i, j, k) of H (its faces on the boundary of H inclusive), built once
    integer function slot_h(i, j, k)
      integer, intent(in) :: i, j, k
      real(8) :: v(3,8)
      if (slotH(i,j,k) == 0) then
        nslotH = nslotH + 1
        if (nslotH > size(tetH, 2)) call grow(tetH, oH)
        v = cell_nodes(blk(iH), i, j, k)
        oH(:,nslotH) = v(:,1)
        call cellTetPlanes(v, v(:,1), tetH(:,nslotH), &
          [i == 1, i == nH(1), j == 1, j == nH(2), k == 1, k == nH(3)])
        slotH(i,j,k) = nslotH
      endif
      slot_h = slotH(i,j,k)
    end function slot_h

    integer function slot_g(i, j, k)
      integer, intent(in) :: i, j, k
      real(8) :: v(3,8)
      if (slotG(i,j,k) == 0) then
        nslotG = nslotG + 1
        if (nslotG > size(tetG, 2)) call grow(tetG, oG)
        v = cell_nodes(blk(iG), i, j, k)
        oG(:,nslotG) = v(:,1)
        call cellTetPlanes(v, v(:,1), tetG(:,nslotG))
        slotG(i,j,k) = nslotG
      endif
      slot_g = slotG(i,j,k)
    end function slot_g

    subroutine grow(t, o)
      type(tet_planes_t), allocatable, intent(inout) :: t(:,:)
      real(8), allocatable, intent(inout) :: o(:,:)
      type(tet_planes_t), allocatable :: t2(:,:)
      real(8), allocatable :: o2(:,:)
      allocate(t2(24, 2*size(t, 2)), o2(3, 2*size(t, 2)))
      t2(:, 1:size(t, 2)) = t
      o2(:, 1:size(t, 2)) = o
      call move_alloc(t2, t)
      call move_alloc(o2, o)
    end subroutine grow

    ! The boundary triangles of H (every face, out of H); the cells of G whose box, padded by snap, meets one
    subroutine find_shell()
      real(8), allocatable :: blo(:,:), bhi(:,:)
      real(8) :: q(3,4), t(3,3,4)
      integer, allocatable :: ids(:)
      integer :: f, m, n, e, nt, inner(3), nf, ghost(3), mm(6), nn(6), nid
      mm = [nH(2), nH(2), nH(1), nH(1), nH(1), nH(1)]
      nn = [nH(3), nH(3), nH(3), nH(3), nH(2), nH(2)]
      nt = 4*sum(mm*nn)
      allocate(blo(3,nt), bhi(3,nt))
      nt = 0
      do f = 1, 6
        do n = 1, nn(f); do m = 1, mm(f)
          call facelet_cells(f, m, n, nH, 1, inner, nf, ghost)
          inner((f + 1)/2) = nf
          q = face_quad(blk(iH), (f + 1)/2, inner, sgH)
          call fan(q, t)
          do e = 1, 4
            nt = nt + 1
            blo(:,nt) = minval(t(:,:,e), dim=2)
            bhi(:,nt) = maxval(t(:,:,e), dim=2)
          enddo
        enddo; enddo
      enddo
      call build_hash(hTri, blo, bhi)
      do k = 1, nG(3); do j = 1, nG(2); do i = 1, nG(1)
        call hash_query(hTri, hGi%blo(:, cell_id([1,1,1], nG, i, j, k)) - snap, &
          hGi%bhi(:, cell_id([1,1,1], nG, i, j, k)) + snap, ids, nid)
        res%shell(i,j,k) = nid > 0
      enddo; enddo; enddo
    end subroutine find_shell

    ! Cells of G off the shell: 6-connected components, each wholly inside H (class 2) or outside (class 0),
    ! decided at the node mean of its first cell in (k, j, i) order
    subroutine classify_components()
      integer, allocatable :: stack(:,:)
      integer :: ns, c(3), nb(3), e, cl, ijk(3)
      logical :: found
      integer, parameter :: off(3,6) = reshape([-1,0,0, 1,0,0, 0,-1,0, 0,1,0, 0,0,-1, 0,0,1], [3,6])
      allocate(stack(3, product(nG)))
      do k = 1, nG(3); do j = 1, nG(2); do i = 1, nG(1)
        if (res%shell(i,j,k) .or. res%cls(i,j,k) >= 0) cycle
        call locate_point(blk(iH), hHi, xnG(:,i,j,k), snap, ijk, found)
        cl = merge(2, 0, found)
        res%cls(i,j,k) = cl
        ns = 1
        stack(:,1) = [i, j, k]
        do while (ns > 0)
          c = stack(:,ns)
          ns = ns - 1
          do e = 1, 6
            nb = c + off(:,e)
            if (any(nb < 1) .or. any(nb > nG)) cycle
            if (res%shell(nb(1),nb(2),nb(3)) .or. res%cls(nb(1),nb(2),nb(3)) >= 0) cycle
            res%cls(nb(1),nb(2),nb(3)) = cl
            ns = ns + 1
            stack(:,ns) = nb
          enddo
        enddo
      enddo; enddo; enddo
    end subroutine classify_components

    ! Every face of a shell cell, once: its 4 fan triangles (along +d) clipped by the tetrahedra of the cells of H;
    ! the covered area vector, area and first moment, and the cones of the covered parts from the node mean of each
    ! adjacent shell cell (outward of that cell). The covered parts of the block-boundary faces of G enter the
    ! divergence-theorem volume.
    subroutine clip_faces()
      real(8) :: q(3,4), t(3,3,4), tl(3,3), poly(3,7), S(3), A, X(3), v, m1(3), sgn
      integer, allocatable :: ids(:)
      integer :: e, nid, c, hc(3), sl, n, np, lo(3), hi(3), idx(3), nmax
      logical :: slo, shi
      allocate(fid1(0:nG(1), nG(2), nG(3)), fid2(nG(1), 0:nG(2), nG(3)), fid3(nG(1), nG(2), 0:nG(3)))
      fid1 = 0; fid2 = 0; fid3 = 0
      nmax = 6*count(res%shell)
      allocate(sfkey(4,nmax), sfS(3,nmax), sfA(nmax), sfX(3,nmax), scS(3,nmax), scA(nmax), scX(3,nmax), sfm(3,nmax))
      nsf = 0
      do d = 1, 3
        do k = 1, nG(3) + merge(1, 0, d == 3)
          do j = 1, nG(2) + merge(1, 0, d == 2)
            do i = 1, nG(1) + merge(1, 0, d == 1)
              idx = [i, j, k]
              idx(d) = idx(d) - 1                      ! node index of the face along d: 0 .. nG(d)
              lo = idx
              hi = idx
              hi(d) = idx(d) + 1
              slo = .false.
              shi = .false.
              if (lo(d) >= 1) slo = res%shell(lo(1),lo(2),lo(3))
              if (hi(d) <= nG(d)) shi = res%shell(hi(1),hi(2),hi(3))
              if (.not. (slo .or. shi)) cycle
              nsf = nsf + 1
              select case (d)
              case (1); fid1(idx(1),idx(2),idx(3)) = nsf
              case (2); fid2(idx(1),idx(2),idx(3)) = nsf
              case (3); fid3(idx(1),idx(2),idx(3)) = nsf
              end select
              sfkey(:,nsf) = [d, idx]
              q = face_quad(blk(iG), d, idx, sgG)
              sfm(:,nsf) = (q(:,1) + q(:,2) + q(:,3) + q(:,4))/4.d0
              call fan(q, t)
              sfS(:,nsf) = 0.d0; sfA(nsf) = 0.d0; sfX(:,nsf) = 0.d0
              scS(:,nsf) = 0.d0; scA(nsf) = 0.d0; scX(:,nsf) = 0.d0
              do e = 1, 4
                call polygonMoments(t(:,:,e), 3, S, A, X)
                sfS(:,nsf) = sfS(:,nsf) + S
                sfA(nsf) = sfA(nsf) + A
                sfX(:,nsf) = sfX(:,nsf) + X
                call hash_query(hHi, minval(t(:,:,e), dim=2) - snap, maxval(t(:,:,e), dim=2) + snap, ids, nid)
                do c = 1, nid
                  hc = id_cell([1,1,1], nH, ids(c))
                  sl = slot_h(hc(1), hc(2), hc(3))
                  do np = 1, 3
                    tl(:,np) = t(:,np,e) - oH(:,sl)
                  enddo
                  do n = 1, 24
                    call clipTriangleByTet(tl, tetH(n,sl), snap, poly, np)
                    if (np < 3) cycle
                    call polygonMoments(poly, np, S, A, X)
                    if (A == 0.d0) cycle
                    sgn = tetH(n,sl)%s
                    scS(:,nsf) = scS(:,nsf) + sgn*S
                    scA(nsf) = scA(nsf) + sgn*A
                    scX(:,nsf) = scX(:,nsf) + sgn*(X + A*oH(:,sl))
                    if (slo) then
                      call polygonCone(poly, np, xnG(:,lo(1),lo(2),lo(3)) - oH(:,sl), v, m1)
                      vcov(lo(1),lo(2),lo(3)) = vcov(lo(1),lo(2),lo(3)) + sgn*v
                      mcov(:,lo(1),lo(2),lo(3)) = mcov(:,lo(1),lo(2),lo(3)) + &
                        sgn*(m1 + v*(oH(:,sl) - blk(iG)%node(lo(1)-1,lo(2)-1,lo(3)-1)%c(1:3)))
                    endif
                    if (shi) then
                      call polygonCone(poly, np, xnG(:,hi(1),hi(2),hi(3)) - oH(:,sl), v, m1)
                      vcov(hi(1),hi(2),hi(3)) = vcov(hi(1),hi(2),hi(3)) - sgn*v
                      mcov(:,hi(1),hi(2),hi(3)) = mcov(:,hi(1),hi(2),hi(3)) - &
                        sgn*(m1 + v*(oH(:,sl) - blk(iG)%node(hi(1)-1,hi(2)-1,hi(3)-1)%c(1:3)))
                    endif
                    if (idx(d) == 0 .or. idx(d) == nG(d)) then
                      call polygonCone(poly, np, xo - oH(:,sl), v, m1)
                      call add_comp(res%vdiv, cdiv, merge(-1.d0, 1.d0, idx(d) == 0)*sgn*v)
                    endif
                  enddo
                enddo
              enddo
            enddo
          enddo
        enddo
      enddo
    end subroutine clip_faces

    ! The fan triangles of every 105 facelet of H (out of H) clipped by the tetrahedra of the shell cells of G,
    ! with the triangle's unit normal as nu: one piece per (facelet, cell of G); the cones of the piece polygons
    ! from the node mean of their cell of G
    subroutine clip_pieces()
      real(8) :: q(3,4), t(3,3,4), tl(3,3), poly(3,7), S(3), A, X(3), v, m1(3), nu(3), sgn, sfac(3), af
      integer, allocatable :: ids(:), lc(:,:), c2(:,:)
      real(8), allocatable :: lS(:,:), lA(:), lX(:,:), s2(:,:), a2(:), x2(:,:)
      integer :: f, m, n, e, nid, c, gc(3), sl, nt, np, inner(3), nf, ghost(3), nl, l, mm(6), nn(6), cap, nout
      character(len=300) :: txt
      cap = 64
      allocate(lc(3,cap), lS(3,cap), lA(cap), lX(3,cap))
      allocate(res%ph(4,64), res%pf(2,64), res%pg(3,64), res%ps(3,64), res%px(3,64))
      res%npc = 0
      mm = [nH(2), nH(2), nH(1), nH(1), nH(1), nH(1)]
      nn = [nH(3), nH(3), nH(3), nH(3), nH(2), nH(2)]
      do f = 1, 6
        if (.not. allocated(is105(f)%m)) cycle
        nout = 0
        do n = 1, nn(f); do m = 1, mm(f)
          if (.not. is105(f)%m(m,n)) cycle
          call facelet_cells(f, m, n, nH, 1, inner, nf, ghost)
          ghost = inner
          ghost((f + 1)/2) = nf
          q = face_quad(blk(iH), (f + 1)/2, ghost, sgH*merge(-1.d0, 1.d0, mod(f, 2) == 1))
          call fan(q, t)
          nl = 0
          sfac = 0.d0
          af = 0.d0
          do e = 1, 4
            nu = 0.5d0*cross_product(t(:,2,e) - t(:,1,e), t(:,3,e) - t(:,1,e))
            sfac = sfac + nu
            af = af + norm(nu)
            if (norm(nu) == 0.d0) cycle
            nu = nu/norm(nu)
            call hash_query(hGi, minval(t(:,:,e), dim=2) - snap, maxval(t(:,:,e), dim=2) + snap, ids, nid)
            do c = 1, nid
              gc = id_cell([1,1,1], nG, ids(c))
              if (.not. res%shell(gc(1),gc(2),gc(3))) cycle
              sl = slot_g(gc(1), gc(2), gc(3))
              do np = 1, 3
                tl(:,np) = t(:,np,e) - oG(:,sl)
              enddo
              do nt = 1, 24
                call clipTriangleByTet(tl, tetG(nt,sl), snap, poly, np, nu)
                if (np < 3) cycle
                call polygonMoments(poly, np, S, A, X)
                if (A == 0.d0) cycle
                sgn = tetG(nt,sl)%s
                do l = 1, nl
                  if (all(lc(:,l) == gc)) exit
                enddo
                if (l > nl) then
                  if (nl == cap) then
                    allocate(c2(3,2*cap), s2(3,2*cap), a2(2*cap), x2(3,2*cap))
                    c2(:,1:cap) = lc; s2(:,1:cap) = lS; a2(1:cap) = lA; x2(:,1:cap) = lX
                    call move_alloc(c2, lc); call move_alloc(s2, lS); call move_alloc(a2, lA); call move_alloc(x2, lX)
                    cap = 2*cap
                  endif
                  nl = nl + 1
                  lc(:,nl) = gc
                  lS(:,nl) = 0.d0; lA(nl) = 0.d0; lX(:,nl) = 0.d0
                  l = nl
                endif
                lS(:,l) = lS(:,l) + sgn*S
                lA(l) = lA(l) + sgn*A
                lX(:,l) = lX(:,l) + sgn*(X + A*oG(:,sl))
                call polygonCone(poly, np, xnG(:,gc(1),gc(2),gc(3)) - oG(:,sl), v, m1)
                vcov(gc(1),gc(2),gc(3)) = vcov(gc(1),gc(2),gc(3)) + sgn*v
                mcov(:,gc(1),gc(2),gc(3)) = mcov(:,gc(1),gc(2),gc(3)) + sgn*m1
                call polygonCone(poly, np, xo - oG(:,sl), v, m1)
                call add_comp(res%vdiv, cdiv, sgn*v)
              enddo
            enddo
          enddo
          ! the pieces of this facelet (a cell of G with a clipped polygon of nonzero area), cells in (k, j, i) order;
          ! the centroid of a piece whose signed area is not positive (tetrahedra of both signs) is the facelet's
          ! node mean
          call order_cells(lc, nl, lS, lA, lX)
          S = 0.d0
          do l = 1, nl
            S = S + lS(:,l)
            hasp(lc(1,l),lc(2,l),lc(3,l)) = .true.
            res%psum(:,lc(1,l),lc(2,l),lc(3,l)) = res%psum(:,lc(1,l),lc(2,l),lc(3,l)) + lS(:,l)
            if (lA(l) > 0.d0) then
              call push_piece([inner, f], [m, n], lc(:,l), lS(:,l), lX(:,l)/lA(l))
            else
              call push_piece([inner, f], [m, n], lc(:,l), lS(:,l), t(:,1,1))
            endif
          enddo
          ! a facelet whose pieces miss part of it lies partly outside G: that part would carry no flux
          if (af > 0.d0) res%pdefect = max(res%pdefect, norm(S - sfac)/af)
          if (norm(S - sfac) > ru*1.d-12*af) nout = nout + 1
        enddo; enddo
        if (nout > 0) then
          write(txt,'(A,I0,A,I0,A,I0,A,I0,A)') '[ERROR] chimera-cut: block ', iH, ' face ', f, ': ', nout, &
            ' facelets declared chimera-cut lie partly outside block ', iG, ': a face of the owner must lie inside '// &
            'the block it cuts'
          call fail(13, trim(txt))
          return
        endif
      enddo
    end subroutine clip_pieces

    subroutine order_cells(lc, nl, lS, lA, lX)
      integer, intent(inout) :: lc(:,:)
      integer, intent(in) :: nl
      real(8), intent(inout) :: lS(:,:), lA(:), lX(:,:)
      integer :: a, b, tc(3)
      real(8) :: ts(3), ta, tx(3)
      do a = 2, nl
        tc = lc(:,a); ts = lS(:,a); ta = lA(a); tx = lX(:,a)
        b = a - 1
        do while (b >= 1)
          if (.not. later(lc(:,b), tc)) exit
          lc(:,b+1) = lc(:,b); lS(:,b+1) = lS(:,b); lA(b+1) = lA(b); lX(:,b+1) = lX(:,b)
          b = b - 1
        enddo
        lc(:,b+1) = tc; lS(:,b+1) = ts; lA(b+1) = ta; lX(:,b+1) = tx
      enddo
    end subroutine order_cells

    subroutine push_piece(hf, mn, gc, S, x)
      integer, intent(in) :: hf(4), mn(2), gc(3)
      real(8), intent(in) :: S(3), x(3)
      integer, allocatable :: i4(:,:), i2(:,:), i3(:,:)
      real(8), allocatable :: r1(:,:), r2(:,:)
      integer :: c
      if (res%npc == size(res%ph, 2)) then
        c = 2*res%npc
        allocate(i4(4,c), i2(2,c), i3(3,c), r1(3,c), r2(3,c))
        i4(:,1:res%npc) = res%ph; i2(:,1:res%npc) = res%pf; i3(:,1:res%npc) = res%pg
        r1(:,1:res%npc) = res%ps; r2(:,1:res%npc) = res%px
        call move_alloc(i4, res%ph); call move_alloc(i2, res%pf); call move_alloc(i3, res%pg)
        call move_alloc(r1, res%ps); call move_alloc(r2, res%px)
      endif
      res%npc = res%npc + 1
      res%ph(:,res%npc) = hf
      res%pf(:,res%npc) = mn
      res%pg(:,res%npc) = gc
      res%ps(:,res%npc) = S
      res%px(:,res%npc) = x
    end subroutine push_piece

    ! Open volume and class of the shell cells; the written open volume and position
    subroutine shell_classes()
      real(8) :: V, o
      character(len=300) :: t
      do k = 1, nG(3); do j = 1, nG(2); do i = 1, nG(1)
        V = blk(iG)%vol(i,j,k)
        if (.not. res%shell(i,j,k)) then
          if (res%cls(i,j,k) == 2) then
            res%vraw(i,j,k) = 0.d0
            res%vopen(i,j,k) = 0.d0
          else
            res%vraw(i,j,k) = V
            res%vopen(i,j,k) = V
          endif
          cycle
        endif
        res%vraw(i,j,k) = V - vcov(i,j,k)
        o = res%vraw(i,j,k)/V
        res%omin = min(res%omin, o)
        res%omax = max(res%omax, o)
        if (res%vraw(i,j,k) < -ru*1.d-12*V .or. res%vraw(i,j,k) > (1.d0 + ru*1.d-12)*V) then
          write(t,'(A,I0,A,3(I0,A),ES9.2,A,ES9.2)') '[ERROR] chimera-cut: block ', iG, ' cell (', i, ', ', j, ', ', k, &
            '): covered volume ', vcov(i,j,k), ' of a cell of volume ', V
          call fail(2, trim(t))
          return
        endif
        if (o <= ru*O_RETIRED .and. .not. hasp(i,j,k)) then
          res%cls(i,j,k) = 2
          res%vopen(i,j,k) = 0.d0
        elseif (hasp(i,j,k) .or. o < 1.d0 - ru*O_UNCUT) then
          res%cls(i,j,k) = 1
          res%vopen(i,j,k) = min(V, max(res%vraw(i,j,k), V_FLOOR*V))
          if (o > 1.d-10) res%xpos(:,i,j,k) = blk(iG)%node(i-1,j-1,k-1)%c(1:3) + &
            (V*(x24G(:,i,j,k) - blk(iG)%node(i-1,j-1,k-1)%c(1:3)) - mcov(:,i,j,k))/res%vraw(i,j,k)
        else
          res%cls(i,j,k) = 0
          res%vopen(i,j,k) = V
        endif
      enddo; enddo; enddo
    end subroutine shell_classes

    ! The listed faces with their open vectors (along +d) and centroids; closure of every cut cell; a face between
    ! a shell cell and a cell off the shell must be covered or open whole
    subroutine open_faces()
      integer :: f, lo(3), hi(3), cl, ch, cnt, e, id
      real(8) :: So(3), Ao, xf(3), clo, h2, sum6(3)
      logical :: listed, closed, bad
      character(len=300) :: t
      character(len=12) :: lim
      cnt = 0
      allocate(res%fkey(4,nsf), res%fs(3,nsf), res%fx(3,nsf))
      do f = 1, nsf
        d = sfkey(1,f)
        lo = sfkey(2:4,f)
        hi = lo
        hi(d) = lo(d) + 1
        cl = -1
        ch = -1
        if (lo(d) >= 1) cl = res%cls(lo(1),lo(2),lo(3))
        if (hi(d) <= nG(d)) ch = res%cls(hi(1),hi(2),hi(3))
        ! a face between a shell cell and one off it: covered whole (retired) or not at all
        if (lo(d) >= 1 .and. hi(d) <= nG(d)) then
          if (res%shell(lo(1),lo(2),lo(3)) .neqv. res%shell(hi(1),hi(2),hi(3))) then
            if (merge(ch, cl, res%shell(lo(1),lo(2),lo(3))) == 2) then
              bad = abs(scA(f) - sfA(f)) > ru*1.d-12*sfA(f)
            else
              bad = abs(scA(f)) > ru*1.d-12*sfA(f)
            endif
            if (bad) then
              write(t,'(A,I0,A,I0,A,3(I0,A))') '[ERROR] chimera-cut: block ', iG, ' face ', d, ' (', lo(1), ', ', &
                lo(2), ', ', lo(3), '): a face between a clipped and an unclipped cell is neither covered nor open (internal)'
              call fail(9, trim(t))
              return
            endif
          endif
        endif
        listed = ((cl == 1 .or. ch == 1) .and. scA(f) > ru*1.d-12*sfA(f)) .or. &
                 ((cl == 0 .or. cl == 1) .and. ch == 2) .or. ((ch == 0 .or. ch == 1) .and. cl == 2)
        if (d == 3 .and. mesh_cfg%meshType == -2) listed = .false.
        So = sfS(:,f) - scS(:,f)
        Ao = sfA(f) - scA(f)
        closed = cl == 2 .or. ch == 2 .or. norm(So) < ru*1.d-13*norm(sfS(:,f))
        if (closed) then
          So = 0.d0
          xf = sfm(:,f)
        else
          xf = (sfX(:,f) - scX(:,f))/Ao
        endif
        sfS(:,f) = So                       ! from here on: the open vector as written
        if (.not. listed) cycle
        cnt = cnt + 1
        res%fkey(:,cnt) = [d, lo]
        res%fs(:,cnt) = So
        res%fx(:,cnt) = xf
      enddo
      res%nface = cnt
      ! closure of every cut cell: outward open vectors minus its pieces
      do k = 1, nG(3); do j = 1, nG(2); do i = 1, nG(1)
        if (res%cls(i,j,k) /= 1) cycle
        sum6 = 0.d0
        do e = 1, 3
          lo = [i, j, k]
          lo(e) = lo(e) - 1
          id = face_id(e, lo)
          sum6 = sum6 - sfS(:,id)
          lo(e) = lo(e) + 1
          id = face_id(e, lo)
          sum6 = sum6 + sfS(:,id)
        enddo
        clo = norm(sum6 - res%psum(:,i,j,k))
        h2 = cell_size(blk(iG), i, j, k)**2
        res%closure = max(res%closure, clo/h2)
        if (clo > min(ru*1.d-11, 5.d-10)*h2) then
          lim = '1e-11'
          if (ru > 1.d0) write(lim,'(ES9.2)') min(ru*1.d-11, 5.d-10)
          write(t,'(A,I0,A,3(I0,A),ES9.2,A)') '[ERROR] chimera-cut: block ', iG, ' cell (', i, ', ', j, ', ', k, &
            '): its open faces and pieces do not close, |defect| = ', clo/h2, ' h^2 (limit '//trim(adjustl(lim))// &
            ' h^2)'
          call fail(1, trim(t))
          return
        endif
      enddo; enddo; enddo
    end subroutine open_faces

    integer function face_id(e, idx)
      integer, intent(in) :: e, idx(3)
      select case (e)
      case (1); face_id = fid1(idx(1),idx(2),idx(3))
      case (2); face_id = fid2(idx(1),idx(2),idx(3))
      case default; face_id = fid3(idx(1),idx(2),idx(3))
      end select
    end function face_id

    ! Volume balance: volume removed from G by cells against the divergence-theorem volume of G n H (pieces, and the
    ! covered parts of the block-boundary faces of G, whole for the boundary faces of retired cells off the shell)
    subroutine check_volume()
      real(8) :: q(3,4), t(3,3,4), v, m1(3)
      integer :: e, f, m, n, inner(3), nf, ghost(3), mm(6), nn(6)
      character(len=300) :: tx
      res%vcut = 0.d0
      do k = 1, nG(3); do j = 1, nG(2); do i = 1, nG(1)
        if (res%cls(i,j,k) >= 1) call add_comp(res%vcut, ccut, blk(iG)%vol(i,j,k) - res%vopen(i,j,k))
      enddo; enddo; enddo
      mm = [nG(2), nG(2), nG(1), nG(1), nG(1), nG(1)]
      nn = [nG(3), nG(3), nG(3), nG(3), nG(2), nG(2)]
      do f = 1, 6
        do n = 1, nn(f); do m = 1, mm(f)
          call facelet_cells(f, m, n, nG, 1, inner, nf, ghost)
          if (res%shell(inner(1),inner(2),inner(3)) .or. res%cls(inner(1),inner(2),inner(3)) /= 2) cycle
          ghost = inner
          ghost((f + 1)/2) = nf
          q = face_quad(blk(iG), (f + 1)/2, ghost, sgG*merge(-1.d0, 1.d0, mod(f, 2) == 1))
          call fan(q, t)
          do e = 1, 4
            call polygonCone(t(:,:,e), 3, xo, v, m1)
            call add_comp(res%vdiv, cdiv, v)
          enddo
        enddo; enddo
      enddo
      res%vcut = res%vcut + ccut
      res%vdiv = res%vdiv + cdiv
      if (abs(res%vcut - res%vdiv) > ru*1.d-10*abs(res%vdiv)) then
        write(tx,'(A,I0,A,I0,A,ES14.7,A,I0,A,ES14.7,A)') '[ERROR] chimera-cut: blocks ', iH, ' and ', iG, &
          ': the cut cells remove ', res%vcut, ' m3 of block ', iG, ', the overlap encloses ', res%vdiv, ' m3'
        call fail(3, trim(tx))
      endif
    end subroutine check_volume

    ! Merging: every cut cell with open fraction below 0.5 - 1e-12, in (k, j, i) order, joins the face neighbour
    ! of G across an interior face that is untouched or cut with open fraction 0.5 - 1e-12 or more and not yet taken,
    ! the one farthest along its summed piece normal (scores within 1e-9 of the best: the first of i-, i+, j-, j+,
    ! k-, k+)
    subroutine merge_small()
      integer, parameter :: off(3,6) = reshape([-1,0,0, 1,0,0, 0,-1,0, 0,1,0, 0,0,-1, 0,0,1], [3,6])
      logical, allocatable :: taken(:,:,:)
      integer, allocatable :: gs(:,:), gp(:,:), ord(:), hg(:,:)
      real(8) :: sc(6), best, o
      integer :: e, nb(3), nbs(3,6), nc, ib, g, hc(3), pc(3), a, b
      character(len=300) :: t
      allocate(taken(nG(1),nG(2),nG(3)), gs(3,product(nG)), gp(3,product(nG)))
      taken = .false.
      res%ngroup = 0
      do k = 1, nG(3); do j = 1, nG(2); do i = 1, nG(1)
        if (res%cls(i,j,k) /= 1) cycle
        if (.not. (res%vopen(i,j,k)/blk(iG)%vol(i,j,k) < O_SMALL)) cycle
        nc = 0
        do e = 1, 6
          nb = [i, j, k] + off(:,e)
          if (any(nb < 1) .or. any(nb > nG)) cycle
          if (taken(nb(1),nb(2),nb(3))) cycle
          o = res%vopen(nb(1),nb(2),nb(3))/blk(iG)%vol(nb(1),nb(2),nb(3))
          if (.not. (res%cls(nb(1),nb(2),nb(3)) == 0 .or. (res%cls(nb(1),nb(2),nb(3)) == 1 .and. o >= O_SMALL))) cycle
          nc = nc + 1
          nbs(:,nc) = nb
          sc(nc) = dot_product(x24G(:,nb(1),nb(2),nb(3)) - res%xpos(:,i,j,k), res%psum(:,i,j,k))
        enddo
        if (nc == 0) then
          write(t,'(A,I0,A,3(I0,A),F6.4,A)') '[ERROR] chimera-cut: block ', iG, ' cell (', i, ', ', j, ', ', k, &
            '): open fraction ', res%vopen(i,j,k)/blk(iG)%vol(i,j,k), &
            ', below 0.5 - 1e-12, and no face neighbour of open fraction 0.5 - 1e-12 or more is free to merge with'
          call fail(4, trim(t))
          return
        endif
        best = maxval(sc(1:nc))
        do ib = 1, nc
          if (sc(ib) >= best - 1.d-9*abs(best)) exit
        enddo
        taken(nbs(1,ib),nbs(2,ib),nbs(3,ib)) = .true.
        taken(i,j,k) = .true.
        res%ngroup = res%ngroup + 1
        gs(:,res%ngroup) = [i, j, k]
        gp(:,res%ngroup) = nbs(:,ib)
      enddo; enddo; enddo
      ! groups numbered by their holder, the lower (k, j, i) member
      allocate(ord(res%ngroup), res%gsmall(3,res%ngroup), res%gpart(3,res%ngroup), hg(3,res%ngroup))
      do g = 1, res%ngroup
        ord(g) = g
        if (later(gs(:,g), gp(:,g))) then
          hg(:,g) = gp(:,g)
        else
          hg(:,g) = gs(:,g)
        endif
      enddo
      do a = 2, res%ngroup
        g = ord(a)
        b = a - 1
        do while (b >= 1)
          if (.not. later(hg(:,ord(b)), hg(:,g))) exit
          ord(b+1) = ord(b)
          b = b - 1
        enddo
        ord(b+1) = g
      enddo
      do a = 1, res%ngroup
        g = ord(a)
        res%gsmall(:,a) = gs(:,g)
        res%gpart(:,a) = gp(:,g)
        hc = hg(:,g)
        res%grp(gs(1,g),gs(2,g),gs(3,g)) = a
        res%grp(gp(1,g),gp(2,g),gp(3,g)) = a
        res%hold(:,gs(1,g),gs(2,g),gs(3,g)) = hc
        res%hold(:,gp(1,g),gp(2,g),gp(3,g)) = hc
      enddo
    end subroutine merge_small

    ! Every 106 facelet of G covered by H to 1e-12 of its area: no flux crosses a 106 face
    subroutine coverage_106()
      integer :: f, m, n, inner(3), nf, ghost(3), idx(3), mm(6), nn(6), id, nbad
      character(len=300) :: t
      mm = [nG(2), nG(2), nG(1), nG(1), nG(1), nG(1)]
      nn = [nG(3), nG(3), nG(3), nG(3), nG(2), nG(2)]
      do f = 1, 6
        if (.not. allocated(is106(f)%m)) cycle
        nbad = 0
        do n = 1, nn(f); do m = 1, mm(f)
          if (.not. is106(f)%m(m,n)) cycle
          call facelet_cells(f, m, n, nG, 1, inner, nf, ghost)
          idx = inner
          idx((f + 1)/2) = nf
          id = face_id((f + 1)/2, idx)
          if (id > 0) then
            if (abs(scA(id) - sfA(id)) > ru*1.d-12*sfA(id)) nbad = nbad + 1
          elseif (res%cls(inner(1),inner(2),inner(3)) /= 2) then
            nbad = nbad + 1
          endif
        enddo; enddo
        if (nbad > 0) then
          write(t,'(A,I0,A,I0,A,I0,A,I0,A)') '[ERROR] chimera-cut: block ', iG, ' face ', f, ': ', nbad, &
            ' facelets declared chimera-cut lie partly outside block ', iH, ': only a face inside the owner can be cut'
          call fail(6, trim(t))
          return
        endif
      enddo
    end subroutine coverage_106

    ! Donor weights: the retired cells and the 106 ghost cells of G from the cells of H; the 105 ghost cells of H
    ! from the cells of G that are not retired (a group at its holder)
    subroutine fills()
      integer :: f, m, n, l, inner(3), nf, ghost(3), mm(6), nn(6), ijk(3), cnt, nbad
      logical :: found
      character(len=300) :: t
      ! retired cells
      allocate(res%ret(count(res%cls == 2)))
      cnt = 0
      do k = 1, nG(3); do j = 1, nG(2); do i = 1, nG(1)
        if (res%cls(i,j,k) /= 2) cycle
        cnt = cnt + 1
        res%ret(cnt)%tgt = [i, j, k]
        res%ret(cnt)%x = x24G(:,i,j,k)
        call fill_one(iH, hHa, res%ret(cnt), DONOR_OWNER, found)
        if (.not. found .or. res%ret(cnt)%n == 0) then
          write(t,'(A,I0,A,3(I0,A),3(ES14.7,A),I0,A)') '[ERROR] chimera-cut: block ', iG, ' cell (', i, ', ', j, &
            ', ', k, ') at (', res%ret(cnt)%x(1), ', ', res%ret(cnt)%x(2), ', ', res%ret(cnt)%x(3), &
            ') lies beyond the first ghost layer of block ', iH, ': no trilinear donor'
          call fail(8, trim(t))
          return
        endif
      enddo; enddo; enddo
      res%nret = cnt
      ! 106 ghost cells of G (two layers)
      mm = [nG(2), nG(2), nG(1), nG(1), nG(1), nG(1)]
      nn = [nG(3), nG(3), nG(3), nG(3), nG(2), nG(2)]
      cnt = 0
      do f = 1, 6
        if (allocated(is106(f)%m)) cnt = cnt + 2*count(is106(f)%m)
      enddo
      allocate(res%f106(cnt))
      cnt = 0
      do f = 1, 6
        if (.not. allocated(is106(f)%m)) cycle
        nbad = 0
        do n = 1, nn(f); do m = 1, mm(f)
          if (.not. is106(f)%m(m,n)) cycle
          do l = 1, 2
            call facelet_cells(f, m, n, nG, l, inner, nf, ghost)
            cnt = cnt + 1
            res%f106(cnt)%tgt = ghost
            res%f106(cnt)%face = f; res%f106(cnt)%fm = m; res%f106(cnt)%fn = n; res%f106(cnt)%layer = l
            res%f106(cnt)%x = x24G(:,ghost(1),ghost(2),ghost(3))
            call fill_one(iH, hHa, res%f106(cnt), DONOR_OWNER, found)
            if (.not. found .or. res%f106(cnt)%n == 0) nbad = nbad + 1
          enddo
        enddo; enddo
        if (nbad > 0) then
          write(t,'(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A)') '[ERROR] chimera-cut: block ', iG, ' face ', f, ': ', nbad, &
            ' ghost cells have no donor in block ', iH, ' (block ', iH, &
            ' extends less than two cells of block ', iG, ' beyond the face)'
          call fail(7, trim(t))
          return
        endif
      enddo
      res%n106 = cnt
      ! 105 ghost cells of H (two layers)
      mm = [nH(2), nH(2), nH(1), nH(1), nH(1), nH(1)]
      nn = [nH(3), nH(3), nH(3), nH(3), nH(2), nH(2)]
      cnt = 0
      do f = 1, 6
        if (allocated(is105(f)%m)) cnt = cnt + 2*count(is105(f)%m)
      enddo
      allocate(res%f105(cnt))
      cnt = 0
      do f = 1, 6
        if (.not. allocated(is105(f)%m)) cycle
        nbad = 0
        do n = 1, nn(f); do m = 1, mm(f)
          if (.not. is105(f)%m(m,n)) cycle
          do l = 1, 2
            call facelet_cells(f, m, n, nH, l, inner, nf, ghost)
            cnt = cnt + 1
            res%f105(cnt)%tgt = ghost
            res%f105(cnt)%face = f; res%f105(cnt)%fm = m; res%f105(cnt)%fn = n; res%f105(cnt)%layer = l
            res%f105(cnt)%x = x24H(:,ghost(1),ghost(2),ghost(3))
            call locate_point(blk(iG), hGi, res%f105(cnt)%x, snap, ijk, found)
            if (found) found = res%cls(ijk(1),ijk(2),ijk(3)) /= 2
            if (found) call fill_one(iG, hGi, res%f105(cnt), DONOR_CUT, found, ijk)
            if (.not. found .or. res%f105(cnt)%n == 0) nbad = nbad + 1
          enddo
        enddo; enddo
        if (nbad > 0) then
          write(t,'(A,I0,A,I0,A,I0,A,I0,A,I0,A)') '[ERROR] chimera-cut: block ', iH, ' face ', f, ': ', nbad, &
            ' ghost cells have no non-retired donor in block ', iG, ' (the overlap is narrower than two cells of block ', &
            iH, ' beyond the cut)'
          call fail(5, trim(t))
          return
        endif
      enddo
      res%n105 = cnt
    end subroutine fills

    ! Donors of one target in block blk(ib) through donor_weights, started at the cell of the hash holding the
    ! target (or start); a trilinear inverse that does not converge stops the pair
    subroutine fill_one(ib, h, fl, rule, found, start)
      integer, intent(in) :: ib
      type(box_hash_t), intent(inout) :: h
      type(cut_fill_t), intent(inout) :: fl
      integer, intent(in) :: rule
      logical, intent(out) :: found
      integer, intent(in), optional :: start(3)
      integer :: ijk(3), ierr
      character(len=300) :: t
      if (present(start)) then
        ijk = start
        found = .true.
      else
        call locate_point(blk(ib), h, fl%x, snap, ijk, found)
      endif
      if (.not. found) return
      call donor_weights(blk(ib), fl%x, rule, ijk, fl%n, fl%d, fl%w, fl%ndrop, ierr, fl%nraw, fl%draw, fl%wraw, &
        res%cls, res%hold, ru)
      if (ierr == 1) then
        write(t,'(A,I0,A,3(ES14.7,A))') '[ERROR] chimera-cut: block ', ib, ': the trilinear inverse at (', fl%x(1), &
          ', ', fl%x(2), ', ', fl%x(3), ') did not converge (internal)'
        call fail(10, trim(t))
      endif
      if (ierr /= 0) then
        fl%n = 0
        found = .false.
      endif
    end subroutine fill_one

  end subroutine cut_pair

  ! One step of a compensated (Neumaier) sum: s + c is the sum of the terms added so far, c the rounding errors of s.
  ! The volume balance adds thousands of cone volumes far larger than their sum; plain summation loses digits with
  ! their number
  pure subroutine add_comp(s, c, x)
    real(8), intent(inout) :: s, c
    real(8), intent(in) :: x
    real(8) :: t
    t = s + x
    if (abs(s) >= abs(x)) then
      c = c + ((s - t) + x)
    else
      c = c + ((x - t) + s)
    endif
    s = t
  end subroutine add_comp

  ! Order (k, j, i): true when a comes after b
  pure logical function later(a, b)
    integer, intent(in) :: a(3), b(3)
    if (a(3) /= b(3)) then
      later = a(3) > b(3)
    elseif (a(2) /= b(2)) then
      later = a(2) > b(2)
    else
      later = a(1) > b(1)
    endif
  end function later

end module cut_overlap_mod
